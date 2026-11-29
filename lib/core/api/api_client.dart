// ignore_for_file: prefer_initializing_formals

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import 'auth_contract_diagnostics.dart';
import 'auth_gateway.dart';
import 'api_failure.dart';

const _officialHost = 'factura.ia3x.com';
const _apiPrefix = '/apix/';

class ApiSession {
  const ApiSession({
    required this.token,
    required this.expiresAt,
    required this.mustChangePassword,
    required this.user,
  });

  final String token;
  final DateTime expiresAt;
  final bool mustChangePassword;
  final Map<String, dynamic> user;
}

/// Cliente limitado a las rutas oficiales de FacturaRD.
class ApiClient implements AuthGateway {
  ApiClient({
    required Dio dio,
    required AppConfig configuration,
    DateTime Function()? clock,
    void Function(String)? diagnostics,
  }) : _dio = dio,
       _configuration = configuration,
       _clock = clock ?? DateTime.now,
       _diagnostics = diagnostics {
    _dio.options
      ..baseUrl = 'https://$_officialHost'
      ..connectTimeout = const Duration(seconds: 15)
      ..sendTimeout = const Duration(seconds: 15)
      ..receiveTimeout = const Duration(seconds: 20)
      ..followRedirects = false
      ..maxRedirects = 0
      ..validateStatus = ((_) => true)
      ..responseType = ResponseType.json;
  }

  final Dio _dio;
  final AppConfig _configuration;
  final DateTime Function() _clock;
  final void Function(String)? _diagnostics;
  String? _activeToken;
  DateTime? _activeExpiry;
  int? _activeGeneration;
  void Function(int)? onSessionUnauthorized;
  void Function(int)? onSessionExpired;

  void bindSession(String? token, DateTime? expiresAt, int generation) {
    _activeToken = token;
    _activeExpiry = expiresAt;
    _activeGeneration = generation;
  }

  @override
  Future<void> register({
    required String email,
    required String firstName,
    required String lastName,
    required String password,
  }) async {
    await _requestWithEnrollment(
      method: 'POST',
      path: '/apix/usuarios',
      data: {
        'correo': email,
        'nombre': firstName,
        'apellido': lastName,
        'clave': password,
      },
    );
  }

  @override
  Future<ApiSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _requestWithEnrollment(
      method: 'POST',
      path: '/apix/auth/login',
      data: {'correo': email, 'clave': password},
    );
    final token = data['token'];
    final expires = data['expira'];
    final forced = data['debe_cambiar_clave'];
    final user = data['usuario'];
    final parsedExpiry = expires is String
        ? DateTime.tryParse(expires)?.toUtc()
        : null;
    if (token is! String ||
        token.isEmpty ||
        parsedExpiry == null ||
        forced is! bool ||
        user is! Map) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return ApiSession(
      token: token,
      expiresAt: parsedExpiry,
      mustChangePassword: forced,
      user: Map<String, dynamic>.from(user),
    );
  }

  @override
  Future<String> resetPassword({required String email}) async {
    final data = await _requestWithEnrollment(
      method: 'POST',
      path: '/apix/auth/reset',
      data: {'correo': email},
    );
    final temporaryPassword = data['clave_temporal'];
    if (temporaryPassword is! String || temporaryPassword.isEmpty) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return temporaryPassword;
  }

  @override
  Future<Map<String, dynamic>> currentUser(String token) =>
      _requestWithToken(
        method: 'GET',
        path: '/apix/auth/me',
        token: token,
      ).then((data) {
        final user = data['usuario'];
        if (user is! Map) {
          throw const ApiFailure(ApiFailureKind.invalidResponse);
        }
        return Map<String, dynamic>.from(user);
      });

  @override
  Future<void> changePassword({
    required String token,
    required String newPassword,
    String? currentPassword,
  }) async {
    await _requestWithToken(
      method: 'POST',
      path: '/apix/auth/cambiar-clave',
      token: token,
      data: {
        if (currentPassword != null && currentPassword.isNotEmpty)
          'actual': currentPassword,
        'nueva': newPassword,
      },
    );
  }

  @override
  Future<void> logout(String token) async {
    await _requestWithToken(
      method: 'POST',
      path: '/apix/auth/logout',
      token: token,
    );
  }

  /// Solo para rutas internas predefinidas; rechaza URL absoluta y prefijos ajenos.
  Future<Map<String, dynamic>> request({
    required String method,
    required String path,
    Map<String, dynamic>? data,
  }) => _send(method: method, path: path, data: data, credential: null);

  Future<Map<String, dynamic>> _requestWithEnrollment({
    required String method,
    required String path,
    Map<String, dynamic>? data,
  }) {
    if (!_configuration.isConfigured) {
      return Future<Map<String, dynamic>>.error(
        const ApiFailure(ApiFailureKind.configuration),
      );
    }
    return _send(
      method: method,
      path: path,
      data: data,
      credential: _configuration.transportMatricula,
    );
  }

  Future<Map<String, dynamic>> _requestWithToken({
    required String method,
    required String path,
    required String token,
    Map<String, dynamic>? data,
  }) {
    if (token == _activeToken &&
        _activeExpiry != null &&
        !_activeExpiry!.isAfter(_clock().toUtc())) {
      onSessionExpired?.call(_activeGeneration!);
      return Future.error(const ApiFailure(ApiFailureKind.unauthorized));
    }
    return _send(
      method: method,
      path: path,
      data: data,
      credential: token,
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> _send({
    required String method,
    required String path,
    required Map<String, dynamic>? data,
    required String? credential,
    bool authenticated = false,
  }) async {
    if (!_isOfficialPath(path)) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    final requestGeneration = authenticated && credential == _activeToken
        ? _activeGeneration
        : null;
    try {
      final response = await _dio.request<dynamic>(
        path,
        data: data,
        options: Options(
          method: method,
          headers: {
            Headers.contentTypeHeader: Headers.jsonContentType,
            Headers.acceptHeader: Headers.jsonContentType,
            'Authorization': ?credential,
          },
        ),
      );
      final status = response.statusCode ?? 0;
      _recordDiagnostic(method, path, status, response.data);
      if (status < 200 || status >= 300) {
        if (status == 401 && requestGeneration != null) {
          onSessionUnauthorized?.call(requestGeneration);
        }
        throw _failureForStatus(status, response);
      }
      final body = response.data;
      if (body is! Map) throw const ApiFailure(ApiFailureKind.invalidResponse);
      final decoded = Map<String, dynamic>.from(body);
      if (decoded['ok'] != true) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      return decoded;
    } on ApiFailure {
      rethrow;
    } on DioException catch (error) {
      _recordDiagnostic(method, path, null, null);
      throw _failureForDio(error);
    } on FormatException {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    } catch (_) {
      throw const ApiFailure(ApiFailureKind.unexpected);
    }
  }

  void _recordDiagnostic(
    String method,
    String path,
    int? status,
    Object? body,
  ) {
    final entry = AuthContractDiagnostics.describe(
      method: method,
      path: path,
      status: status,
      body: body,
    );
    if (entry != null) _diagnostics?.call(entry);
  }

  bool _isOfficialPath(String path) {
    final uri = Uri.tryParse(path);
    return uri != null &&
        !uri.hasScheme &&
        !uri.hasAuthority &&
        path.startsWith(_apiPrefix) &&
        !path.contains('..') &&
        !path.toLowerCase().contains('%2e') &&
        !uri.hasFragment;
  }

  ApiFailure _failureForStatus(int status, Response<dynamic> response) {
    return switch (status) {
      401 => const ApiFailure(ApiFailureKind.unauthorized),
      404 => const ApiFailure(ApiFailureKind.notFound),
      409 => const ApiFailure(ApiFailureKind.conflict),
      422 => const ApiFailure(ApiFailureKind.validation),
      429 => ApiFailure(
        ApiFailureKind.rateLimited,
        retryAfter: _retryAfter(response),
      ),
      >= 500 => const ApiFailure(ApiFailureKind.server),
      _ => const ApiFailure(ApiFailureKind.unexpected),
    };
  }

  Duration? _retryAfter(Response<dynamic> response) {
    final header = response.headers.value('retry-after');
    final seconds = int.tryParse(header ?? '');
    if (seconds != null) return Duration(seconds: seconds);
    final body = response.data;
    final retry = body is Map ? body['reintentar_en'] : null;
    return retry is int ? Duration(seconds: retry) : null;
  }

  ApiFailure _failureForDio(DioException error) {
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => const ApiFailure(
        ApiFailureKind.timeout,
      ),
      DioExceptionType.connectionError => const ApiFailure(
        ApiFailureKind.network,
      ),
      _ => const ApiFailure(ApiFailureKind.network),
    };
  }
}

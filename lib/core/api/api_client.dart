// ignore_for_file: prefer_initializing_formals

import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import 'auth_contract_diagnostics.dart';
import 'auth_gateway.dart';
import 'api_failure.dart';
import 'h2_contract_diagnostics.dart';
import 'h3_contract_diagnostics.dart';
import 'h4_contract_diagnostics.dart';
import 'h5_contract_diagnostics.dart';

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
    Map<String, dynamic>? query,
  }) => _send(
    method: method,
    path: path,
    data: data,
    query: query,
    credential: null,
  );

  Future<Map<String, dynamic>> requestWithToken({
    required String method,
    required String path,
    required String token,
    Map<String, dynamic>? data,
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) => _requestWithToken(
    method: method,
    path: path,
    token: token,
    data: data,
    query: query,
    cancelToken: cancelToken,
  );

  Future<Uint8List> requestBytesWithToken({
    required String path,
    required String token,
    CancelToken? cancelToken,
  }) async {
    if (!_isOfficialPath(path) ||
        !RegExp(r'^/apix/facturas/[^/]+/pdf$').hasMatch(path)) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    if (token == _activeToken &&
        _activeExpiry != null &&
        !_activeExpiry!.isAfter(_clock().toUtc())) {
      onSessionExpired?.call(_activeGeneration!);
      throw const ApiFailure(ApiFailureKind.unauthorized);
    }
    try {
      final response = await _dio.get<List<int>>(
        path,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.bytes,
          headers: {
            'Authorization': token,
            Headers.acceptHeader: 'application/pdf',
          },
        ),
      );
      final status = response.statusCode ?? 0;
      if (status == 401 && token == _activeToken && _activeGeneration != null) {
        onSessionUnauthorized?.call(_activeGeneration!);
      }
      if (status < 200 || status >= 300) {
        throw _failureForStatus(status, response);
      }
      final mime = response.headers
          .value(Headers.contentTypeHeader)
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      final bytes = response.data;
      if (mime != 'application/pdf' ||
          bytes == null ||
          bytes.isEmpty ||
          bytes.length > 20 * 1024 * 1024) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      if (kDebugMode) {
        _diagnostics?.call(
          'H4 GET /facturas/{id}/pdf HTTP $status pdf=bytes tamaño=${bytes.length}',
        );
      }
      return Uint8List.fromList(bytes);
    } on ApiFailure {
      rethrow;
    } on DioException catch (error) {
      throw _failureForDio(error);
    }
  }

  Future<Map<String, dynamic>> readCourseContent({
    required String path,
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) {
    final allowed =
        path == '/apix/noticias' ||
        RegExp(r'^/apix/noticias/[0-9]+$').hasMatch(path) ||
        path == '/apix/videos' ||
        path == '/apix/foro/preguntas' ||
        RegExp(r'^/apix/foro/preguntas/[^/]+$').hasMatch(path);
    if (!allowed || !_configuration.isConfigured || !_isOfficialPath(path)) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    return _send(
      method: 'GET',
      path: path,
      data: null,
      query: query,
      credential: _configuration.transportMatricula,
      cancelToken: cancelToken,
    );
  }

  Future<Map<String, dynamic>> uploadImageWithToken({
    required String path,
    required String field,
    required Uint8List bytes,
    required String mime,
    required Map<String, String> fields,
    required String token,
    CancelToken? cancelToken,
  }) async {
    final profile =
        path == '/apix/auth/me/foto' && field == 'foto' && fields.isEmpty;
    final attachment =
        RegExp(r'^/apix/facturas/[^/]+/adjuntos$').hasMatch(path) &&
        field == 'archivo' &&
        fields.length == 1 &&
        fields['categoria'] == 'foto';
    if (!_isOfficialPath(path) ||
        (!profile && !attachment) ||
        !{'image/jpeg', 'image/png', 'image/webp'}.contains(mime) ||
        bytes.isEmpty ||
        bytes.length > 6 * 1024 * 1024) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    if (token == _activeToken &&
        _activeExpiry != null &&
        !_activeExpiry!.isAfter(_clock().toUtc())) {
      onSessionExpired?.call(_activeGeneration!);
      throw const ApiFailure(ApiFailureKind.unauthorized);
    }
    final generation = token == _activeToken ? _activeGeneration : null;
    final form = FormData.fromMap({
      ...fields,
      field: MultipartFile.fromBytes(
        bytes,
        filename:
            'imagen.${mime == 'image/png'
                ? 'png'
                : mime == 'image/webp'
                ? 'webp'
                : 'jpg'}',
        contentType: MediaType.parse(mime),
      ),
    });

    try {
      final response = await _dio.post<dynamic>(
        path,
        data: form,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Authorization': token,
            Headers.acceptHeader: Headers.jsonContentType,
          },
        ),
      );
      final status = response.statusCode ?? 0;
      if (kDebugMode) {
        _diagnostics?.call(
          'H5 POST ${profile ? '/auth/me/foto' : '/facturas/{id}/adjuntos'} HTTP $status imagen=${mime == 'image/jpeg'
              ? 'jpeg'
              : mime == 'image/png'
              ? 'png'
              : 'webp'} tamano=${bytes.length <= 1024 * 1024 ? 'hasta_1MB' : 'hasta_6MB'}',
        );
      }
      if (status == 401 && generation != null) {
        onSessionUnauthorized?.call(generation);
      }
      if (status < 200 || status >= 300) {
        throw _failureForStatus(status, response);
      }
      final body = response.data;
      if (body is! Map ||
          body.keys.any((key) => key is! String) ||
          body['ok'] != true) {
        throw const ApiFailure(ApiFailureKind.uncertain);
      }
      return Map<String, dynamic>.from(body);
    } on ApiFailure {
      rethrow;
    } on DioException catch (error) {
      throw mutationFailure(_failureForDio(error));
    }
  }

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
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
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
      query: query,
      credential: token,
      authenticated: true,
      cancelToken: cancelToken,
    );
  }

  Future<Map<String, dynamic>> _send({
    required String method,
    required String path,
    required Map<String, dynamic>? data,
    Map<String, dynamic>? query,
    required String? credential,
    bool authenticated = false,
    CancelToken? cancelToken,
  }) async {
    if (!_isOfficialPath(path)) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    final requestGeneration = authenticated && credential == _activeToken
        ? _activeGeneration
        : null;
    final mutation =
        method == 'POST' ||
        method == 'PUT' ||
        method == 'DELETE' ||
        method == 'PATCH';
    try {
      final response = await _dio.request<dynamic>(
        path,
        data: data,
        queryParameters: query,
        cancelToken: cancelToken,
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
      _recordDiagnostic(method, path, status, response.data, data);
      if (status < 200 || status >= 300) {
        if (status == 401 && requestGeneration != null) {
          onSessionUnauthorized?.call(requestGeneration);
        }
        throw _failureForStatus(status, response);
      }
      if (method == 'POST' &&
          (path == '/apix/foro/preguntas' ||
              RegExp(r'^/apix/foro/preguntas/[^/]+/respuestas$')
                  .hasMatch(path))) {
        // The contract guarantees HTTP 201, with no response schema.
        if (status != 201) throw const ApiFailure(ApiFailureKind.uncertain);
        return const {};
      }
      final body = response.data;
      if (body is! Map || body.keys.any((key) => key is! String)) {
        _recordH4ShareStage(method, path, 'cuerpo_http_invalido');
        throw ApiFailure(
          mutation ? ApiFailureKind.uncertain : ApiFailureKind.invalidResponse,
          statusCode: status,
        );
      }
      final decoded = Map<String, dynamic>.from(body);
      if (decoded['ok'] != true) {
        _recordH4ShareStage(method, path, 'ok_invalido');
        throw ApiFailure(
          mutation ? ApiFailureKind.uncertain : ApiFailureKind.invalidResponse,
          statusCode: status,
        );
      }
      _recordH4ShareStage(method, path, 'cuerpo_json_aceptado');
      return decoded;
    } on ApiFailure {
      rethrow;
    } on DioException catch (error) {
      _recordDiagnostic(method, path, null, null, data);
      final failure = _failureForDio(error);
      throw mutation ? mutationFailure(failure) : failure;
    } on FormatException {
      throw ApiFailure(
        mutation ? ApiFailureKind.uncertain : ApiFailureKind.invalidResponse,
      );
    }
  }

  void _recordDiagnostic(
    String method,
    String path,
    int? status,
    Object? body,
    Object? request,
  ) {
    if (!kDebugMode || _diagnostics == null) return;
    final entry = AuthContractDiagnostics.describe(
      method: method,
      path: path,
      status: status,
      body: body,
    );
    final h2Entry = H2ContractDiagnostics.describe(
      method: method,
      path: path,
      status: status,
      body: body,
    );
    if (entry != null) _diagnostics.call(entry);
    if (h2Entry != null) _diagnostics.call(h2Entry);
    final h3Entry = H3ContractDiagnostics.describe(
      method: method,
      path: path,
      status: status,
      request: request,
      body: body,
    );
    if (h3Entry != null) _diagnostics.call(h3Entry);
    final h4Entry = H4ContractDiagnostics.describe(method, path, status, body);
    if (h4Entry != null) _diagnostics.call(h4Entry);
    final h5Entry = H5ContractDiagnostics.describe(method, path, status, body);
    if (h5Entry != null) _diagnostics.call(h5Entry);
    for (final line in H2ContractDiagnostics.catalogDetails(
      method: method,
      path: path,
      status: status,
      body: body,
    )) {
      _diagnostics.call(line);
    }
  }

  void _recordH4ShareStage(String method, String path, String stage) {
    if (kDebugMode &&
        method == 'POST' &&
        RegExp(r'^/apix/facturas/[^/]+/compartir$').hasMatch(path)) {
      _diagnostics?.call('H4 POST /facturas/{id}/compartir etapa=$stage');
    }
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
      401 => const ApiFailure(ApiFailureKind.unauthorized, statusCode: 401),
      404 => const ApiFailure(ApiFailureKind.notFound, statusCode: 404),
      409 => const ApiFailure(ApiFailureKind.conflict, statusCode: 409),
      422 => ApiFailure(
        ApiFailureKind.validation,
        statusCode: 422,
        message: _safeServerMessage(response.data),
      ),
      429 => ApiFailure(
        ApiFailureKind.rateLimited,
        retryAfter: _retryAfter(response),
        statusCode: 429,
      ),
      >= 500 => ApiFailure(ApiFailureKind.server, statusCode: status),
      _ => ApiFailure(ApiFailureKind.unexpected, statusCode: status),
    };
  }

  String? _safeServerMessage(Object? body) {
    if (body is! Map) return null;
    final value = body['error'] ?? body['mensaje'];
    if (value is! String) return null;
    final message = value.trim();
    if (message.isEmpty ||
        message.length > 160 ||
        RegExp(
          r'[\x00-\x1f<>@\\/]|https?:|\b\d{5,}\b|token|correo|matr[ií]cula|rnc|uid',
          caseSensitive: false,
        ).hasMatch(message)) {
      return null;
    }
    return message;
  }

  Duration? _retryAfter(Response<dynamic> response) {
    final header = response.headers.value('retry-after');
    final seconds = int.tryParse(header ?? '');
    if (seconds != null && seconds > 0) return Duration(seconds: seconds);
    final body = response.data;
    final retry = body is Map ? body['reintentar_en'] : null;
    return retry is int && retry > 0
        ? Duration(seconds: retry)
        : const Duration(seconds: 60);
  }

  ApiFailure _failureForDio(DioException error) {
    return switch (error.type) {
      DioExceptionType.cancel => const ApiFailure(ApiFailureKind.cancelled),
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

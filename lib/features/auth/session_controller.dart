import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';
import 'auth_gateway.dart';
import 'session_store.dart';

enum SessionStatus {
  initializing,
  unauthenticated,
  authenticating,
  passwordChangeRequired,
  authenticated,
  validationPending,
  storageFailure,
}

enum AuthAction { register, login, reset, change, logout, validate }

class SessionController extends ChangeNotifier
    implements PrivateApi, PrivateBinaryApi, PrivateImageApi, CourseContentApi {
  SessionController({
    required AuthGateway gateway,
    required this._store,
    DateTime Function()? clock,
    Timer Function(Duration, void Function())? timerFactory,
  }) : _gateway = gateway,
       _clock = clock ?? DateTime.now,
       _timerFactory = timerFactory ?? Timer.new {
    if (gateway is ApiClient) {
      gateway.onSessionUnauthorized = (generation) =>
          unawaited(invalidateGeneration(generation));
      gateway.onSessionExpired = (generation) =>
          unawaited(invalidateGeneration(generation, expired: true));
    }
  }

  final AuthGateway _gateway;
  final SessionStore _store;
  final DateTime Function() _clock;
  final Timer Function(Duration, void Function()) _timerFactory;
  SessionStatus _status = SessionStatus.initializing;
  ApiSession? _session;
  PersistedSession? _pending;
  String? _message;
  bool _busy = false;
  bool _disposed = false;
  bool _deletionPending = false;
  int _generation = 0;
  Future<void> _storageQueue = Future.value();
  Future<void>? _closing;
  Timer? _expiryTimer;
  final Map<AuthAction, DateTime> _blockedUntil = {};
  final Map<AuthAction, Timer> _rateTimers = {};
  final Set<CancelToken> _privateRequests = {};

  SessionStatus get status => _status;
  String? get message => _message;
  bool get isBusy => _busy;
  @override
  bool get canAccessPrivateArea =>
      _status == SessionStatus.authenticated && !_expired;
  @override
  int get sessionEpoch => _generation;
  Map<String, dynamic>? get user => _session?.user;
  bool get _expired =>
      _session != null && !_session!.expiresAt.isAfter(_clock().toUtc());
  bool isActionBlocked(AuthAction action) =>
      _blockedUntil[action]?.isAfter(_clock().toUtc()) ?? false;
  bool get isValidationBlocked => isActionBlocked(AuthAction.validate);
  bool get canRetryPending =>
      !_busy && (_deletionPending || !isValidationBlocked);
  bool get isDeletionPending => _deletionPending;

  @override
  Future<Map<String, dynamic>> requestPrivate({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  }) async {
    if (!canAccessPrivateArea || _disposed || _gateway is! ApiClient) {
      throw const ApiFailure(ApiFailureKind.unauthorized);
    }
    final token = _session!.token;
    final generation = _generation;
    final cancelToken = CancelToken();
    _privateRequests.add(cancelToken);
    try {
      final result = await (_gateway).requestWithToken(
        method: method,
        path: path,
        token: token,
        query: query,
        data: data,
        cancelToken: cancelToken,
      );
      if (!_current(generation) || !canAccessPrivateArea) {
        throw const ApiFailure(ApiFailureKind.cancelled);
      }
      return result;
    } finally {
      _privateRequests.remove(cancelToken);
    }
  }

  @override
  Future<Uint8List> requestPrivateBytes(String path) async {
    if (!canAccessPrivateArea || _disposed || _gateway is! ApiClient) {
      throw const ApiFailure(ApiFailureKind.unauthorized);
    }
    final generation = _generation;
    final cancelToken = CancelToken();
    _privateRequests.add(cancelToken);
    try {
      final bytes = await (_gateway).requestBytesWithToken(
        path: path,
        token: _session!.token,
        cancelToken: cancelToken,
      );
      if (!_current(generation) || !canAccessPrivateArea) {
        throw const ApiFailure(ApiFailureKind.cancelled);
      }
      return bytes;
    } finally {
      _privateRequests.remove(cancelToken);
    }
  }

  @override
  Future<Map<String, dynamic>> uploadPrivateImage({
    required String path,
    required String field,
    required Uint8List bytes,
    required String mime,
    Map<String, String> fields = const {},
  }) async {
    if (!canAccessPrivateArea || _disposed || _gateway is! ApiClient) {
      throw const ApiFailure(ApiFailureKind.unauthorized);
    }
    final generation = _generation;
    final cancelToken = CancelToken();
    _privateRequests.add(cancelToken);
    try {
      final result = await (_gateway).uploadImageWithToken(
        path: path,
        field: field,
        bytes: bytes,
        mime: mime,
        fields: fields,
        token: _session!.token,
        cancelToken: cancelToken,
      );
      if (!_current(generation) || !canAccessPrivateArea) {
        throw const ApiFailure(ApiFailureKind.cancelled);
      }
      return result;
    } finally {
      _privateRequests.remove(cancelToken);
    }
  }

  @override
  Future<Map<String, dynamic>> readCourseContent({
    required String path,
    Map<String, dynamic>? query,
  }) async {
    if (!canAccessPrivateArea || _disposed || _gateway is! ApiClient) {
      throw const ApiFailure(ApiFailureKind.unauthorized);
    }
    final generation = _generation;
    final cancelToken = CancelToken();
    _privateRequests.add(cancelToken);
    try {
      final result = await (_gateway).readCourseContent(
        path: path,
        query: query,
        cancelToken: cancelToken,
      );
      if (!_current(generation) || !canAccessPrivateArea) {
        throw const ApiFailure(ApiFailureKind.cancelled);
      }
      return result;
    } finally {
      _privateRequests.remove(cancelToken);
    }
  }

  void updateProfilePhoto(String url) {
    if (!canAccessPrivateArea || _session == null) return;
    _session = ApiSession(
      token: _session!.token,
      expiresAt: _session!.expiresAt,
      mustChangePassword: _session!.mustChangePassword,
      user: {..._session!.user, 'foto_url': url},
    );
    notifyListeners();
  }

  Future<void> retryPending() async {
    if (!canRetryPending || _disposed) return;
    if (_deletionPending) {
      final generation = ++_generation;
      _set(status: SessionStatus.initializing, busy: true);
      final close = _closeLocal(
        generation,
        message: 'Sesión eliminada del dispositivo.',
      );
      _closing = close;
      try {
        await close;
      } finally {
        _closing = null;
      }
      return;
    }
    await restore();
  }

  void _bind() {
    _cancelPrivateRequests();
    if (_gateway is ApiClient) {
      (_gateway).bindSession(
        _session?.token ?? _pending?.token,
        _session?.expiresAt ?? _pending?.expiresAt,
        _generation,
      );
    }
  }

  void _cancelPrivateRequests() {
    for (final token in _privateRequests) {
      token.cancel();
    }
    _privateRequests.clear();
  }

  void _scheduleExpiry() {
    _expiryTimer?.cancel();
    final expiry = _session?.expiresAt;
    if (expiry == null) return;
    final remaining = expiry.difference(_clock().toUtc());
    if (remaining <= Duration.zero) {
      unawaited(invalidateGeneration(_generation, expired: true));
      return;
    }
    _expiryTimer = _timerFactory(
      remaining,
      () => unawaited(invalidateGeneration(_generation, expired: true)),
    );
  }

  Future<void> onForeground() async {
    if (_expired) await invalidateGeneration(_generation, expired: true);
  }

  Future<void> _mutateStore(Future<void> Function() operation) {
    final result = _storageQueue.then((_) => operation());
    _storageQueue = result.then((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> restore() async {
    if (_busy || _disposed || isValidationBlocked) return;
    if (_deletionPending) {
      await retryPending();
      return;
    }
    final generation = ++_generation;
    _set(status: SessionStatus.initializing, busy: true, message: null);
    try {
      if (_store is InvalidationMarkerStore &&
          await (_store as InvalidationMarkerStore).hasInvalidationPending()) {
        if (!_current(generation)) return;
        _deletionPending = true;
        _set(
          status: SessionStatus.storageFailure,
          busy: false,
          message: 'La eliminación local está pendiente. Reintenta el borrado.',
        );
        await retryPending();
        return;
      }
      final stored = await _store.read();
      if (!_current(generation)) return;
      if (stored == null) {
        _set(status: SessionStatus.unauthenticated, busy: false);
        return;
      }
      _pending = stored;
      _bind();
      if (!stored.expiresAt.isAfter(_clock().toUtc())) {
        await invalidateGeneration(generation, expired: true);
        return;
      }
      try {
        final user = await _gateway.currentUser(stored.token);
        if (!_current(generation)) return;
        _session = ApiSession(
          token: stored.token,
          expiresAt: stored.expiresAt,
          mustChangePassword: stored.mustChangePassword,
          user: user,
        );
        _pending = null;
        _bind();
        _scheduleExpiry();
        _set(
          status: stored.mustChangePassword
              ? SessionStatus.passwordChangeRequired
              : SessionStatus.authenticated,
          busy: false,
        );
      } on ApiFailure catch (error) {
        if (!_current(generation)) return;
        if (error.kind == ApiFailureKind.unauthorized) {
          await invalidateGeneration(generation);
          return;
        }
        _recordFailure(AuthAction.validate, error);
        _set(
          status: SessionStatus.validationPending,
          busy: false,
          message: error.kind == ApiFailureKind.rateLimited
              ? _messageFor(error, AuthAction.validate)
              : 'No se pudo validar la sesión. Reintenta con conexión.',
        );
      } catch (_) {
        if (_current(generation)) {
          _set(
            status: SessionStatus.validationPending,
            busy: false,
            message: 'No se pudo validar la sesión.',
          );
        }
      }
    } on SessionDataCorrupt {
      if (_current(generation)) await invalidateGeneration(generation);
    } catch (_) {
      if (_current(generation)) {
        _set(
          status: SessionStatus.storageFailure,
          busy: false,
          message: 'No se pudo leer la sesión segura.',
        );
      }
    }
  }

  Future<void> login({required String email, required String password}) async {
    if (_busy ||
        _disposed ||
        isActionBlocked(AuthAction.login) ||
        _status == SessionStatus.storageFailure) {
      return;
    }
    final generation = ++_generation;
    _set(busy: true, message: null);
    try {
      final session = await _gateway.login(email: email, password: password);
      if (!_current(generation)) return;
      if (!session.expiresAt.isAfter(_clock().toUtc())) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      await _mutateStore(
        () => _store.write(
          PersistedSession(
            session.token,
            session.expiresAt,
            session.mustChangePassword,
          ),
        ),
      );
      if (!_current(generation)) return;
      _session = session;
      _pending = null;
      _bind();
      _scheduleExpiry();
      _set(
        status: session.mustChangePassword
            ? SessionStatus.passwordChangeRequired
            : SessionStatus.authenticated,
        busy: false,
      );
    } catch (error) {
      if (!_current(generation)) return;
      _recordFailure(AuthAction.login, error);
      _set(
        status: SessionStatus.unauthenticated,
        busy: false,
        message: _messageFor(error, AuthAction.login),
      );
    }
  }

  Future<bool> register({
    required String email,
    required String firstName,
    required String lastName,
    required String password,
  }) async {
    if (_busy || _disposed || isActionBlocked(AuthAction.register)) {
      return false;
    }
    final generation = _generation;
    _set(busy: true, message: null);
    try {
      await _gateway.register(
        email: email,
        firstName: firstName,
        lastName: lastName,
        password: password,
      );
      if (_current(generation)) {
        _set(
          busy: false,
          message: 'Registro completado. Ya puedes iniciar sesión.',
        );
        return true;
      }
      return false;
    } catch (error) {
      if (!_current(generation)) return false;
      _recordFailure(AuthAction.register, error);
      if (_current(generation)) {
        _set(busy: false, message: _messageFor(error, AuthAction.register));
      }
      return false;
    }
  }

  Future<String?> resetPassword({required String email}) async {
    if (_busy || _disposed || isActionBlocked(AuthAction.reset)) return null;
    final generation = _generation;
    _set(busy: true, message: null);
    try {
      final result = await _gateway.resetPassword(email: email);
      if (_current(generation)) _set(busy: false);
      return _current(generation) ? result : null;
    } catch (error) {
      if (!_current(generation)) return null;
      _recordFailure(AuthAction.reset, error);
      if (_current(generation)) {
        _set(busy: false, message: _messageFor(error, AuthAction.reset));
      }
      return null;
    }
  }

  Future<void> changePassword({
    required String newPassword,
    String? currentPassword,
  }) async {
    final session = _session;
    if (session == null ||
        _busy ||
        _disposed ||
        isActionBlocked(AuthAction.change)) {
      return;
    }
    if (_expired) {
      await invalidateGeneration(_generation, expired: true);
      return;
    }
    final generation = _generation;
    var validating = false;
    _set(busy: true, message: null);
    try {
      await _gateway.changePassword(
        token: session.token,
        newPassword: newPassword,
        currentPassword: currentPassword,
      );
      if (!_current(generation)) return;
      // El contrato no garantiza vigencia del token tras cambiar la clave.
      final updated = ApiSession(
        token: session.token,
        expiresAt: session.expiresAt,
        mustChangePassword: false,
        user: session.user,
      );
      _session = null;
      _pending = PersistedSession(updated.token, updated.expiresAt, false);
      _bind();
      _set(
        status: SessionStatus.validationPending,
        busy: true,
        message: 'Validando sesión después del cambio de contraseña.',
      );
      await _mutateStore(
        () => _store.write(
          PersistedSession(updated.token, updated.expiresAt, false),
        ),
      );
      if (!_current(generation)) return;
      validating = true;
      final user = await _gateway.currentUser(updated.token);
      if (!_current(generation)) return;
      _pending = null;
      _session = ApiSession(
        token: updated.token,
        expiresAt: updated.expiresAt,
        mustChangePassword: false,
        user: user,
      );
      _bind();
      _set(
        status: SessionStatus.authenticated,
        busy: false,
        message: 'Contraseña actualizada.',
      );
    } catch (error) {
      if (!_current(generation)) return;
      _recordFailure(
        validating ? AuthAction.validate : AuthAction.change,
        error,
      );
      _set(
        status: _pending == null ? null : SessionStatus.validationPending,
        busy: false,
        message: _messageFor(
          error,
          validating ? AuthAction.validate : AuthAction.change,
        ),
      );
    }
  }

  Future<void> logout() async {
    if (_disposed || _closing != null) return _closing;
    final token = _session?.token ?? _pending?.token;
    final generation = ++_generation;
    _session = null;
    _pending = null;
    _deletionPending = true;
    _expiryTimer?.cancel();
    _bind();
    _set(status: SessionStatus.initializing, busy: true);
    final close = _closeLocal(generation, message: 'Sesión cerrada.');
    _closing = close;
    if (token != null) {
      unawaited(_gateway.logout(token).catchError((Object _) {}));
    }
    try {
      await close;
    } finally {
      _closing = null;
    }
  }

  Future<void> invalidateGeneration(
    int generation, {
    bool expired = false,
  }) async {
    if (!_current(generation) || _closing != null) return _closing;
    final next = ++_generation;
    _session = null;
    _pending = null;
    _deletionPending = true;
    _expiryTimer?.cancel();
    _bind();
    _set(status: SessionStatus.initializing, busy: true);
    final close = _closeLocal(
      next,
      message: expired
          ? 'La sesión expiró. Inicia sesión nuevamente.'
          : 'La sesión dejó de ser válida.',
    );
    _closing = close;
    try {
      await close;
    } finally {
      _closing = null;
    }
  }

  Future<void> _closeLocal(int generation, {required String message}) async {
    try {
      await _mutateStore(() async {
        if (_store is InvalidationMarkerStore) {
          try {
            await (_store as InvalidationMarkerStore).markInvalidationPending();
          } catch (_) {
            // Aun si falla la marca, se intenta borrar el token.
          }
        }
        await _store.clear();
        if (_store is InvalidationMarkerStore) {
          await (_store as InvalidationMarkerStore).clearInvalidationPending();
        }
      });
      if (_current(generation)) {
        _deletionPending = false;
        _set(
          status: SessionStatus.unauthenticated,
          busy: false,
          message: message,
        );
      }
    } catch (_) {
      if (_current(generation)) {
        _set(
          status: SessionStatus.storageFailure,
          busy: false,
          message: 'No se pudo borrar la sesión segura. Reintenta.',
        );
      }
    }
  }

  bool _current(int generation) => !_disposed && generation == _generation;

  void _recordFailure(AuthAction action, Object error) {
    if (error is! ApiFailure || error.kind != ApiFailureKind.rateLimited) {
      return;
    }
    final wait = error.retryAfter != null && error.retryAfter! > Duration.zero
        ? error.retryAfter!
        : const Duration(seconds: 60);
    final actions = switch (action) {
      AuthAction.login || AuthAction.register || AuthAction.reset => [
        AuthAction.login,
        AuthAction.register,
        AuthAction.reset,
      ],
      _ => [action],
    };
    for (final blockedAction in actions) {
      _blockedUntil[blockedAction] = _clock().toUtc().add(wait);
      _rateTimers[blockedAction]?.cancel();
      _rateTimers[blockedAction] = Timer(wait, () {
        if (!_disposed) notifyListeners();
      });
    }
  }

  String _messageFor(Object error, AuthAction action) {
    if (error is! ApiFailure) {
      return 'No se pudo completar la operación. Intenta de nuevo.';
    }
    return switch (error.kind) {
      ApiFailureKind.configuration => 'Falta configurar la matrícula local.',
      ApiFailureKind.unauthorized =>
        action == AuthAction.login
            ? 'Correo o contraseña no válidos.'
            : 'La matrícula o sesión fue rechazada.',
      ApiFailureKind.notFound =>
        action == AuthAction.reset
            ? 'No existe una cuenta con ese correo.'
            : 'No se encontró el recurso solicitado.',
      ApiFailureKind.conflict =>
        action == AuthAction.register
            ? 'Ya existe una cuenta con ese correo. Inicia sesión o usa otro correo.'
            : 'La operación entra en conflicto con un registro existente.',
      ApiFailureKind.validation => 'Revisa los datos ingresados.',
      ApiFailureKind.rateLimited =>
        'Límite alcanzado. Espera ${((_blockedUntil[action]?.difference(_clock().toUtc()).inMilliseconds ?? 60000) / 1000).ceil().clamp(1, 86400)} segundos antes de reintentar.',
      ApiFailureKind.timeout ||
      ApiFailureKind.network => 'No hay conexión disponible. Intenta de nuevo.',
      _ => 'Respuesta inesperada. Intenta de nuevo.',
    };
  }

  void _set({SessionStatus? status, bool? busy, String? message}) {
    if (_disposed) return;
    _status = status ?? _status;
    _busy = busy ?? _busy;
    _message = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelPrivateRequests();
    ++_generation;
    _expiryTimer?.cancel();
    for (final timer in _rateTimers.values) {
      timer.cancel();
    }
    if (_gateway is ApiClient) {
      (_gateway).onSessionUnauthorized = null;
      (_gateway).onSessionExpired = null;
    }
    super.dispose();
  }
}

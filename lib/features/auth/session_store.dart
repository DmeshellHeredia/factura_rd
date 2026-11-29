import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PersistedSession {
  const PersistedSession(this.token, this.expiresAt, this.mustChangePassword);

  final String token;
  final DateTime expiresAt;
  final bool mustChangePassword;
}

abstract interface class SessionStore {
  Future<PersistedSession?> read();
  Future<void> write(PersistedSession session);
  Future<void> clear();
}

/// Marca separada del registro de sesión: un borrado fallido no autoriza
/// revalidar el token al reiniciar.
abstract interface class InvalidationMarkerStore {
  Future<bool> hasInvalidationPending();
  Future<void> markInvalidationPending();
  Future<void> clearInvalidationPending();
}

class SecureSessionStore implements SessionStore, InvalidationMarkerStore {
  SecureSessionStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _sessionKey = 'facturard.auth.session.v2';
  static const _invalidationKey = 'facturard.auth.invalidation_pending.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<void> clear() => _storage.delete(key: _sessionKey);

  @override
  Future<bool> hasInvalidationPending() async =>
      (await _storage.read(key: _invalidationKey)) == 'true';

  @override
  Future<void> markInvalidationPending() =>
      _storage.write(key: _invalidationKey, value: 'true');

  @override
  Future<void> clearInvalidationPending() =>
      _storage.delete(key: _invalidationKey);

  @override
  Future<PersistedSession?> read() async {
    final value = await _storage.read(key: _sessionKey);
    if (value == null) return null;
    try {
      final data = jsonDecode(value);
      if (data is! Map<String, dynamic>) throw const FormatException();
      final token = data['token'];
      final expiry = data['expiresAt'];
      final forced = data['mustChangePassword'];
      final parsed = expiry is String
          ? DateTime.tryParse(expiry)?.toUtc()
          : null;
      if (token is! String ||
          token.isEmpty ||
          parsed == null ||
          forced is! bool) {
        throw const FormatException();
      }
      return PersistedSession(token, parsed, forced);
    } on FormatException {
      throw const SessionDataCorrupt();
    }
  }

  @override
  Future<void> write(PersistedSession session) async {
    await _storage.write(
      key: _sessionKey,
      value: jsonEncode({
        'token': session.token,
        'expiresAt': session.expiresAt.toUtc().toIso8601String(),
        'mustChangePassword': session.mustChangePassword,
      }),
    );
  }
}

class SessionDataCorrupt implements Exception {
  const SessionDataCorrupt();
  @override
  String toString() => 'SessionDataCorrupt';
}

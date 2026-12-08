import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PendingEmissionState {
  const PendingEmissionState({this.uid, this.legacyUnowned = false});
  final String? uid;
  final bool legacyUnowned;
}

abstract interface class UncertainEmissionStore {
  Future<PendingEmissionState> read(String ownerId);
  Future<void> write(String ownerId, String uid);
  Future<void> clear(String ownerId, String uid);
}

abstract interface class SecureValues {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureValues implements SecureValues {
  FlutterSecureValues([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class PendingStoreConflict implements Exception {
  const PendingStoreConflict();
}

class PendingStoreCorrupt implements Exception {
  const PendingStoreCorrupt();
}

/// Solo guarda UID por ID estable de usuario. El marcador v1 sin dueño se conserva.
class SecureUncertainEmissionStore implements UncertainEmissionStore {
  SecureUncertainEmissionStore([SecureValues? values])
    : _values = values ?? FlutterSecureValues();

  static const _key = 'facturard.invoice.pending_by_user.v2';
  static const _legacyKey = 'facturard.invoice.pending_uid.v1';
  static Future<void> _queue = Future<void>.value();
  final SecureValues _values;

  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return result;
  }

  Future<Map<String, String>> _load() async {
    final raw = await _values.read(_key);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> ||
          decoded['version'] != 2 ||
          decoded['pending'] is! Map<String, dynamic>) {
        throw const PendingStoreCorrupt();
      }
      final pending = decoded['pending'] as Map<String, dynamic>;
      if (pending.values.any((value) => value is! String)) {
        throw const PendingStoreCorrupt();
      }
      return pending.cast<String, String>();
    } on FormatException {
      throw const PendingStoreCorrupt();
    } on TypeError {
      throw const PendingStoreCorrupt();
    }
  }

  Future<void> _save(Map<String, String> pending) =>
      _values.write(_key, jsonEncode({'version': 2, 'pending': pending}));

  @override
  Future<PendingEmissionState> read(String ownerId) => _serial(() async {
    if (ownerId.isEmpty) throw const PendingStoreConflict();
    final legacy = await _values.read(_legacyKey);
    final pending = await _load();
    return PendingEmissionState(
      uid: pending[ownerId],
      legacyUnowned: legacy != null,
    );
  });

  @override
  Future<void> write(String ownerId, String uid) => _serial(() async {
    if (ownerId.isEmpty ||
        uid.isEmpty ||
        uid.length > 40 ||
        await _values.read(_legacyKey) != null) {
      throw const PendingStoreConflict();
    }
    final pending = await _load();
    if (pending.containsKey(ownerId)) throw const PendingStoreConflict();
    pending[ownerId] = uid;
    await _save(pending);
  });

  @override
  Future<void> clear(String ownerId, String uid) => _serial(() async {
    if (ownerId.isEmpty || uid.isEmpty) throw const PendingStoreConflict();
    final pending = await _load();
    if (pending[ownerId] != uid) throw const PendingStoreConflict();
    pending.remove(ownerId);
    await _save(pending);
  });
}

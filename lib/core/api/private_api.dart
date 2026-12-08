import 'package:flutter/foundation.dart';

/// Operaciones de módulos privados sin exponer el token a sus controladores.
abstract interface class PrivateApi implements Listenable {
  bool get canAccessPrivateArea;
  int get sessionEpoch;

  Future<Map<String, dynamic>> requestPrivate({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  });
}

abstract interface class PrivateBinaryApi {
  Future<Uint8List> requestPrivateBytes(String path);
}

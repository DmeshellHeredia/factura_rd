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

abstract interface class PrivateImageApi {
  Future<Map<String, dynamic>> uploadPrivateImage({
    required String path,
    required String field,
    required Uint8List bytes,
    required String mime,
    Map<String, String> fields,
  });
}

abstract interface class CourseContentApi {
  Future<Map<String, dynamic>> readCourseContent({
    required String path,
    Map<String, dynamic>? query,
  });
}

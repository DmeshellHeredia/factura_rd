// ignore_for_file: prefer_initializing_formals

enum ApiFailureKind {
  configuration,
  invalidRequest,
  invalidResponse,
  timeout,
  network,
  unauthorized,
  notFound,
  conflict,
  validation,
  rateLimited,
  server,
  cancelled,
  uncertain,
  ambiguous,
  unexpected,
}

/// Error seguro para UI: no conserva ni imprime credenciales o cuerpos HTTP.
class ApiFailure implements Exception {
  const ApiFailure(this.kind, {this.message, this.retryAfter, this.statusCode});

  final ApiFailureKind kind;
  final String? message;
  final Duration? retryAfter;

  /// Código HTTP cuando hubo respuesta; null para fallos locales o de transporte.
  final int? statusCode;

  @override
  String toString() => 'ApiFailure($kind)';
}

/// Una escritura pudo aplicarse aunque la respuesta no lo confirme.
ApiFailure mutationFailure(ApiFailure failure) => switch (failure.kind) {
  ApiFailureKind.timeout ||
  ApiFailureKind.network ||
  ApiFailureKind.invalidResponse => const ApiFailure(ApiFailureKind.uncertain),
  _ => failure,
};

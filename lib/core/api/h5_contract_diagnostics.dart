class H5ContractDiagnostics {
  static String? describe(
    String method,
    String path,
    int? status,
    Object? body,
  ) {
    final route = path == '/apix/estadisticas' && method == 'GET'
        ? '/estadisticas'
        : RegExp(r'^/apix/facturas/[^/]+/adjuntos$').hasMatch(path) &&
              method == 'GET'
        ? '/facturas/{id}/adjuntos'
        : null;
    if (route == null) return null;
    final data = body is Map ? body : null;
    final summary = data?['resumen'];
    final days = data?['por_dia'];
    final attachments = data?['adjuntos'];
    String type(Object? value) => switch (value) {
      null => 'ausente',
      int() => 'entero',
      num() => 'numero',
      String() => 'string',
      bool() => 'bool',
      List() => 'lista',
      Map() => 'mapa',
      _ => 'otro',
    };
    return 'H5 $method $route HTTP ${status ?? 'sin_respuesta'} '
        'ok=${type(data?['ok'])} '
        'resumen=${type(summary)} '
        'facturas=${type(summary is Map ? summary['facturas'] : null)} '
        'total=${type(summary is Map ? summary['total'] : null)} '
        'itbis=${type(summary is Map ? summary['itbis'] : null)} '
        'por_dia=${type(days)} dias=${days is List ? days.length : 'ausente'} '
        'adjuntos=${type(attachments)} cantidad=${attachments is List ? attachments.length : 'ausente'}';
  }
}

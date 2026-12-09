/// Solo forma y cardinalidad; nunca identifica facturas ni personas.
class H4ContractDiagnostics {
  static String? describe(
    String method,
    String path,
    int? status,
    Object? body,
  ) {
    if (method != 'GET' && method != 'POST') return null;
    if (method == 'POST' &&
        RegExp(r'^/apix/facturas/[^/]+/compartir$').hasMatch(path)) {
      final map = body is Map ? body : null;
      return 'H4 POST /facturas/{id}/compartir '
          'HTTP ${status ?? 'sin_respuesta'} '
          'etapa=${status == null ? 'sin_respuesta_http' : 'http_recibido'} '
          'cuerpo=${_type(body)} ok=${_type(map?['ok'])} '
          'url=${_type(map?['url'])} enlace=${_type(map?['enlace'])} '
          'expira=${_type(map?['expira'])} '
          'expiracion=${_type(map?['expiracion'])} '
          'horas=${_type(map?['horas'])} '
          'whatsapp_url=${_type(map?['whatsapp_url'])} '
          'mailto_url=${_type(map?['mailto_url'])}';
    }
    final route = path == '/apix/facturas/calcular'
        ? '/facturas/calcular'
        : path == '/apix/facturas'
        ? '/facturas'
        : RegExp(r'^/apix/facturas/[^/]+/estado$').hasMatch(path)
        ? '/facturas/{id}/estado'
        : RegExp(r'^/apix/facturas/[^/]+$').hasMatch(path)
        ? '/facturas/{id}'
        : null;
    if (route == null) return null;
    final map = body is Map ? body : null;
    final list = map?['facturas'];
    final invoice = map?['factura'];
    final location = invoice is Map ? invoice['ubicacion'] : null;
    return 'H4 $method $route HTTP ${status ?? 'sin_respuesta'} '
        'ok=${map?['ok'] is bool} lista=${list is List ? list.length : 'ausente'} '
        'detalle=${invoice is Map} ubicacion=${location is Map} '
        'estado=${map?['estado_dgii'] is String || invoice is Map && invoice['estado_dgii'] is String}';
  }

  static String _type(Object? value) => switch (value) {
    null => 'ausente',
    String() => 'string',
    bool() => 'bool',
    num() => 'number',
    List() => 'list',
    Map() => 'map',
    _ => 'otro',
  };
}

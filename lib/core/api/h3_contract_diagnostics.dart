/// Diagnóstico H3: solo nombres/tipos y cifras de cardinalidad.
/// La activación en ApiClient ocurre exclusivamente en debug.
class H3ContractDiagnostics {
  static String? describe({
    required String method,
    required String path,
    required int? status,
    required Object? request,
    required Object? body,
  }) {
    final route = _route(path);
    if (route == null) return null;
    final sent = request is Map ? request : null;
    final received = body is Map ? body : null;
    final values = <String>[
      'H3 $method $route HTTP ${status ?? 'sin_respuesta'}',
    ];
    if (method == 'POST') {
      for (final field in [
        'tipo_ecf',
        'cliente_id',
        'latitud',
        'longitud',
        'uid',
      ]) {
        values.add('$field=${_type(sent?[field])}');
      }
      final items = sent?['items'];
      values.add('cantidad_items=${items is List ? items.length : 'ausente'}');
      if (items is List && items.isNotEmpty && items.first is Map) {
        final first = items.first as Map;
        for (final field in [
          'producto_id',
          'descripcion',
          'cantidad',
          'precio_unitario',
          'tasa_itbis',
          'bien_servicio',
          'unidad_medida',
          'descuento',
        ]) {
          values.add('item.$field=${_type(first[field])}');
        }
      }
    }
    values.add('ok=${_type(received?['ok'])}');
    if (route == '/facturas/calcular') {
      final calc = received?['calculo'];
      values.add('calculo=${_type(calc)}');
      if (calc is Map) {
        for (final field in [
          'cantidad_items',
          'descuentos',
          'gravado_18',
          'gravado_16',
          'exento',
          'subtotal',
          'itbis_18',
          'itbis_16',
          'total_itbis',
          'total',
          'avisos',
          'valida_para_emitir',
          'envio_dgii',
          'tipo_ecf',
          'items',
        ]) {
          values.add('calculo.$field=${_type(calc[field])}');
        }
        final calculatedItems = calc['items'];
        values.add(
          'calculo.items.cantidad=${calculatedItems is List ? calculatedItems.length : 'ausente'}',
        );
        if (calculatedItems is List &&
            calculatedItems.isNotEmpty &&
            calculatedItems.first is Map) {
          final first = calculatedItems.first as Map;
          for (final field in [
            'descripcion',
            'cantidad',
            'precio_unitario',
            'tasa_itbis',
            'descuento',
            'subtotal',
            'itbis',
            'total',
          ]) {
            values.add('calculo.item.$field=${_type(first[field])}');
          }
        }
      }
    } else if (route == '/facturas' || route == '/facturas/{id}') {
      final invoice = received?['factura'];
      values.add('factura=${_type(invoice)}');
      if (invoice is Map) {
        for (final field in [
          'id',
          'uid',
          'tipo_ecf',
          'ncf',
          'total',
          'estado_dgii',
        ]) {
          values.add('factura.$field=${_type(invoice[field])}');
        }
        values.add(
          'estado_documentado=${_knownStatus(invoice['estado_dgii'])}',
        );
      }
      if (route == '/facturas' && method == 'GET') {
        final list = received?['facturas'];
        values.add('facturas=${_type(list)}');
        values.add('cantidad=${list is List ? list.length : 'ausente'}');
        if (list is List && list.isNotEmpty && list.first is Map) {
          final first = list.first as Map;
          values.add('facturas.item.uid=${_type(first['uid'])}');
          values.add('facturas.item.tipo_ecf=${_type(first['tipo_ecf'])}');
        }
      }
    } else if (route == '/facturas/{id}/estado') {
      for (final field in [
        'ncf',
        'track_id',
        'estado_dgii',
        'nombre_estado',
        'cambio',
        'es_final',
        'mensaje_dgii',
        'consultado_en',
        'sugerencia',
      ]) {
        values.add('$field=${_type(received?[field])}');
      }
      values.add(
        'estado_documentado=${_knownStatus(received?['estado_dgii'])}',
      );
      if (received?['es_final'] is bool) {
        values.add('final=${received!['es_final']}');
      }
    }
    values.add('estructura=${_structure(route, method, received)}');
    values.add('faltantes=${_missing(route, method, received)}');
    return values.join(' ');
  }

  static String? _route(String path) {
    if (path == '/apix/facturas') return '/facturas';
    if (path == '/apix/facturas/calcular') return '/facturas/calcular';
    if (RegExp(r'^/apix/facturas/[^/]+/estado$').hasMatch(path)) {
      return '/facturas/{id}/estado';
    }
    if (RegExp(r'^/apix/facturas/[^/]+$').hasMatch(path)) {
      return '/facturas/{id}';
    }
    return null;
  }

  static String _type(Object? value) => switch (value) {
    null => 'ausente',
    bool() => 'bool',
    int() => 'entero',
    num() => 'numero',
    String() => 'string',
    List() => 'lista',
    Map() => 'mapa',
    _ => 'otro',
  };

  static bool _knownStatus(Object? value) =>
      {'enviado', 'aceptado', 'aceptado_obs', 'rechazado'}.contains(value);

  static String _structure(String route, String method, Map? body) {
    if (body == null) return 'cuerpo_no_objeto';
    if (body['ok'] is! bool) return 'ok_no_bool';
    if (body['ok'] != true) return 'respuesta_error';
    if (route == '/facturas/calcular' && body['calculo'] is! Map) {
      return 'calculo_no_mapa';
    }
    if (route == '/facturas' && method == 'POST' && body['factura'] is! Map) {
      return 'factura_no_mapa';
    }
    if (route == '/facturas/{id}/estado' &&
        !_knownStatus(body['estado_dgii'])) {
      return 'estado_desconocido';
    }
    return 'ninguna';
  }

  static String _missing(String route, String method, Map? body) {
    if (body == null || body['ok'] != true) return 'no_evaluable';
    final required = switch ((route, method)) {
      ('/facturas/calcular', 'POST') => ['calculo'],
      ('/facturas', 'POST') || ('/facturas/{id}', 'GET') => ['factura'],
      ('/facturas', 'GET') => ['facturas', 'total', 'pagina'],
      ('/facturas/{id}/estado', 'GET') => ['estado_dgii', 'es_final'],
      _ => <String>[],
    };
    return required.where((field) => body[field] == null).join(',').isEmpty
        ? 'ninguno'
        : required.where((field) => body[field] == null).join(',');
  }
}

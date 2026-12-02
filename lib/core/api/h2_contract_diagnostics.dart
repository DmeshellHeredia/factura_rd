import 'catalog_code.dart';

/// Resumen de contratos H2 para depuración; nunca incorpora valores privados.
class H2ContractDiagnostics {
  static String? describe({
    required String method,
    required String path,
    required int? status,
    required Object? body,
  }) {
    final route = _route(path);
    if (route == null) return null;
    final response = body is Map ? body : null;
    final fields = <String>[
      'H2 $method $route HTTP ${status ?? 'sin_respuesta'}',
      'ok=${_fieldType(response, 'ok')}',
    ];
    if (route == '/clientes' || route == '/productos') {
      final key = route == '/clientes' ? 'clientes' : 'productos';
      if (method == 'GET') {
        for (final field in ['total', 'pagina', 'por_pagina']) {
          fields.add('$field=${_safeInt(response?[field])}');
        }
        fields.add('$key=${_fieldType(response, key)}');
        fields.add(
          'cantidad=${response?[key] is List ? (response![key] as List).length : 'ausente'}',
        );
      } else {
        final entity = route == '/clientes' ? 'cliente' : 'producto';
        fields.add('$entity=${_fieldType(response, entity)}');
      }
    } else if (route == '/clientes/{id}' || route == '/productos/{id}') {
      final entity = route.startsWith('/clientes') ? 'cliente' : 'producto';
      fields.add('$entity=${_fieldType(response, entity)}');
      final value = response?[entity];
      if (value is Map) {
        for (final key
            in entity == 'cliente'
                ? ['id', 'nombre', 'rnc', 'latitud', 'longitud']
                : ['id', 'nombre', 'precio', 'codigo', 'tasa_itbis']) {
          fields.add('$entity.$key=${_fieldType(value, key)}');
        }
      }
    } else if (route == '/rnc/{rnc}') {
      fields.add('contribuyente=${_fieldType(response, 'contribuyente')}');
      final taxpayer = response?['contribuyente'];
      if (taxpayer is Map) {
        for (final key in [
          'rnc',
          'nombre',
          'estado',
          'facturador_electronico',
        ]) {
          fields.add('contribuyente.$key=${_fieldType(taxpayer, key)}');
        }
      }
    } else if (route.startsWith('/catalogos/')) {
      final catalog = route.substring('/catalogos/'.length);
      fields.add('catalogo=${_fieldType(response, 'catalogo')}');
      fields.add('total=${_safeInt(response?['total'])}');
      final items = response?['items'];
      fields.add('items=${_fieldType(response, 'items')}');
      fields.add('cantidad=${items is List ? items.length : 'ausente'}');
      fields.add('campos=${_catalogFields(items)}');
      fields.add('rechazo=${_catalogRejection(response, catalog)}');
      if (items is List) {
        final codes = items
            .whereType<Map>()
            .map((e) => e['codigo'])
            .map(_publicCode)
            .whereType<String>()
            .take(100)
            .toList();
        fields.add('codigos=${codes.join(',')}');
      }
    }
    return fields.join(' ');
  }

  /// Una línea por opción pública para evitar truncar el resumen de logcat.
  static List<String> catalogDetails({
    required String method,
    required String path,
    required int? status,
    required Object? body,
  }) {
    final route = _route(path);
    if (method != 'GET' ||
        status != 200 ||
        route == null ||
        !route.startsWith('/catalogos/') ||
        body is! Map ||
        body['items'] is! List) {
      return const [];
    }
    final name = route.substring('/catalogos/'.length);
    final items = body['items'] as List;
    final lines = <String>[];
    for (var index = 0; index < items.length && index < 60; index++) {
      final item = items[index];
      if (item is! Map) continue;
      final values = <String>[];
      for (final entry in item.entries) {
        final key = entry.key;
        if (key is! String || !_safeFieldName(key)) continue;
        final value = _publicCatalogValue(key, entry.value);
        if (value != null) values.add('$key:$value');
      }
      if (values.isNotEmpty) {
        lines.add('H2 catálogo=$name item=$index valores=${values.join(',')}');
      }
    }
    if (items.length > 60) {
      lines.add('H2 catálogo=$name opciones_restantes=${items.length - 60}');
    }
    return lines;
  }

  static String _catalogFields(Object? items) {
    if (items is! List || items.isEmpty || items.first is! Map) {
      return 'ausente';
    }
    final fields = <String>[];
    for (final entry in (items.first as Map).entries) {
      final key = entry.key;
      if (key is String && _safeFieldName(key)) {
        fields.add('$key:${_type(entry.value)}');
      }
    }
    return fields.isEmpty ? 'ausente' : fields.take(20).join(',');
  }

  static String _catalogRejection(Map? response, String name) {
    if (response == null) return 'cuerpo:no_objeto';
    if (response['ok'] != true) return 'ok:no_true';
    if (response['catalogo'] is! String) {
      return 'catalogo:${_fieldType(response, 'catalogo')}';
    }
    if (response['catalogo'] != name) return 'catalogo:distinto';
    final items = response['items'];
    if (items is! List) return 'items:${_fieldType(response, 'items')}';
    final codes = <String>{};
    for (var index = 0; index < items.length; index++) {
      final item = items[index];
      if (item is! Map || item.keys.any((key) => key is! String)) {
        return 'items[$index]:${_type(item)}';
      }
      final code = normalizeCatalogCode(name, item['codigo']);
      if (code == null) {
        return 'items[$index].codigo:${_fieldType(item, 'codigo')}';
      }
      if (item['nombre'] is! String) {
        return 'items[$index].nombre:${_fieldType(item, 'nombre')}';
      }
      if ((item['nombre'] as String).trim().isEmpty) {
        return 'items[$index].nombre:vacio';
      }
      if (!codes.add(code)) return 'items[$index].codigo:duplicado';
    }
    if (response['total'] is! int) {
      return 'total:${_fieldType(response, 'total')}';
    }
    if (response['total'] != items.length) return 'total:distinto';
    return 'ninguno';
  }

  static bool _safeFieldName(String name) =>
      RegExp(r'^[A-Za-z_][A-Za-z_0-9]{0,39}$').hasMatch(name) &&
      !{
        'token',
        'rnc',
        'correo',
        'email',
        'clave',
        'password',
        'matricula',
        'latitud',
        'longitud',
        'precio',
      }.contains(name.toLowerCase());

  static String? _publicCode(Object? value) {
    if (value is int && value >= 0 && value <= 999999) return '$value';
    if (value is String && RegExp(r'^\d{1,6}$').hasMatch(value)) return value;
    return null;
  }

  static String? _publicCatalogValue(String key, Object? value) {
    const codeFields = {
      'codigo',
      'cod',
      'code',
      'id',
      'valor',
      'value',
      'tasa',
      'porcentaje',
      'unidad_medida',
      'bien_servicio',
    };
    const labelFields = {
      'nombre',
      'descripcion',
      'etiqueta',
      'label',
      'texto',
      'detalle',
    };
    if (codeFields.contains(key.toLowerCase())) {
      final code = _publicCode(value);
      if (code != null) return code;
    }
    if ((labelFields.contains(key.toLowerCase()) || key == 'valor') &&
        value is String &&
        value.isNotEmpty &&
        value.length <= 80 &&
        !RegExp(r'\d{7,}').hasMatch(value) &&
        RegExp(r'^[A-Za-zÀ-ÿ0-9 .,%()/+\-]+$').hasMatch(value)) {
      return value;
    }
    return null;
  }

  static String? _route(String path) {
    if (path == '/apix/clientes') return '/clientes';
    if (path == '/apix/productos') return '/productos';
    if (RegExp(r'^/apix/clientes/[^/]+$').hasMatch(path)) {
      return '/clientes/{id}';
    }
    if (RegExp(r'^/apix/productos/[^/]+$').hasMatch(path)) {
      return '/productos/{id}';
    }
    if (RegExp(r'^/apix/rnc/[^/]+$').hasMatch(path)) return '/rnc/{rnc}';
    if (RegExp(
      r'^/apix/catalogos/(provincias|municipios|tasas_itbis|unidades_medida|bien_servicio)$',
    ).hasMatch(path)) {
      return path.substring(5);
    }
    return null;
  }

  static String _safeInt(Object? value) =>
      value is int && value >= 0 ? '$value' : _type(value);
  static String _fieldType(Map? map, String key) {
    if (map == null || !map.containsKey(key)) return 'ausente';
    if (map[key] == null) return 'null';
    return _type(map[key]);
  }

  static String _type(Object? value) => switch (value) {
    null => 'ausente',
    bool _ => 'bool',
    String _ => 'string',
    int _ => 'int',
    num _ => 'number',
    Map _ => 'map',
    List _ => 'list',
    _ => 'otro',
  };
}

/// Resume únicamente la forma de seis respuestas de autenticación conocidas.
/// No incorpora valores, headers, cuerpos ni nombres de campos desconocidos.
class AuthContractDiagnostics {
  static const _fields = <String, List<String>>{
    'POST /apix/usuarios': ['ok', 'mensaje', 'usuario'],
    'POST /apix/auth/login': [
      'ok',
      'mensaje',
      'token',
      'expira',
      'debe_cambiar_clave',
      'usuario',
    ],
    'GET /apix/auth/me': ['ok', 'usuario'],
    'POST /apix/auth/reset': ['ok', 'mensaje', 'clave_temporal'],
    'POST /apix/auth/cambiar-clave': ['ok', 'mensaje'],
    'POST /apix/auth/logout': ['ok', 'mensaje', 'cerrado'],
  };
  static const _userFields = [
    'id',
    'correo',
    'nombre',
    'apellido',
    'matricula',
  ];

  static String? describe({
    required String method,
    required String path,
    required int? status,
    required Object? body,
  }) {
    final route = '$method $path';
    final fields = _fields[route];
    if (fields == null) return null;
    final response = body is Map ? body : null;
    final parts = <String>[
      'H1.1 $method ${path.substring(5)} HTTP ${status ?? 'sin_respuesta'}',
    ];
    for (final field in fields) {
      parts.add('$field=${_type(response, field)}');
    }
    if (fields.contains('usuario')) {
      final user = response?['usuario'];
      final userMap = user is Map ? user : null;
      for (final field in _userFields) {
        parts.add('usuario.$field=${_type(userMap, field)}');
      }
      if (userMap != null) {
        parts.add(
          'usuario.otros=${userMap.keys.where((key) => !_userFields.contains(key)).length}',
        );
      }
    }
    final valid =
        status != null &&
        status >= 200 &&
        status < 300 &&
        response?['ok'] == true &&
        switch (route) {
          'POST /apix/usuarios' ||
          'GET /apix/auth/me' => response?['usuario'] is Map,
          'POST /apix/auth/login' =>
            response?['token'] is String &&
                response?['expira'] is String &&
                response?['debe_cambiar_clave'] is bool &&
                response?['usuario'] is Map,
          'POST /apix/auth/reset' => response?['clave_temporal'] is String,
          _ => true,
        };
    parts.add('valida=$valid');
    return parts.join(' ');
  }

  static String _type(Map? map, String key) {
    if (map == null || !map.containsKey(key)) return 'ausente';
    final value = map[key];
    if (value == null) return 'null';
    if (value is bool) return 'bool';
    if (value is String) return 'string';
    if (value is int) return 'int';
    if (value is num) return 'number';
    if (value is Map) return 'map';
    if (value is List) return 'list';
    return 'otro';
  }
}

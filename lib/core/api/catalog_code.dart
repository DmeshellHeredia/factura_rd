/// Normalizes the five H2 catalog code domains without coercing arbitrary JSON.
/// Geographic strings retain leading zeroes; integer codes must already have
/// six digits, as observed for the mixed province response.
String? normalizeCatalogCode(String catalog, Object? value) {
  final raw = switch (value) {
    String code => code,
    int code => '$code',
    _ => null,
  };
  if (raw == null) return null;
  if (catalog == 'provincias' || catalog == 'municipios') {
    return RegExp(r'^\d{6}$').hasMatch(raw) && raw != '000000' ? raw : null;
  }
  if (!RegExp(r'^(0|[1-9]\d{0,5})$').hasMatch(raw)) return null;
  final code = int.parse(raw);
  return switch (catalog) {
    'tasas_itbis' => {0, 16, 18}.contains(code) ? raw : null,
    'unidades_medida' => code > 0 ? raw : null,
    'bien_servicio' => {1, 2}.contains(code) ? raw : null,
    _ => null,
  };
}

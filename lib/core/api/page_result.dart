import 'api_failure.dart';

class PageResult<T> {
  const PageResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });
  final List<T> items;
  final int total;
  final int page;
  final int pageSize;

  bool get hasNext => page * pageSize < total;
}

Map<String, dynamic> requireObject(Object? value) {
  if (value is! Map<String, dynamic>) {
    throw const ApiFailure(ApiFailureKind.invalidResponse);
  }
  return value;
}

String requireString(Map<String, dynamic> value, String key) {
  final field = value[key];
  if (field is! String) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return field;
}

String? optionalString(Map<String, dynamic> value, String key) {
  final field = value[key];
  if (field == null) return null;
  if (field is! String) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return field;
}

double? optionalDouble(Map<String, dynamic> value, String key) {
  final field = value[key];
  if (field == null) return null;
  if (field is! num || !field.isFinite) {
    throw const ApiFailure(ApiFailureKind.invalidResponse);
  }
  return field.toDouble();
}

int? optionalInt(Map<String, dynamic> value, String key) {
  final field = value[key];
  if (field == null) return null;
  if (field is! int) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return field;
}

bool? optionalBool(Map<String, dynamic> value, String key) {
  final field = value[key];
  if (field == null) return null;
  if (field is! bool) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return field;
}

num requireNumber(Map<String, dynamic> value, String key) {
  final field = value[key];
  if (field is! num || !field.isFinite) {
    throw const ApiFailure(ApiFailureKind.invalidResponse);
  }
  return field;
}

int requireInt(Map<String, dynamic> value, String key) {
  final field = value[key];
  if (field is! int) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return field;
}

int requirePositiveInt(Map<String, dynamic> value, String key) {
  final result = requireInt(value, key);
  if (result <= 0) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return result;
}

int requireNonNegativeInt(Map<String, dynamic> value, String key) {
  final result = requireInt(value, key);
  if (result < 0) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return result;
}

List<dynamic> requireList(Map<String, dynamic> value, String key) {
  final field = value[key];
  if (field is! List) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return field;
}

void requireOk(Map<String, dynamic> value) {
  if (value['ok'] != true) {
    throw const ApiFailure(ApiFailureKind.invalidResponse);
  }
}

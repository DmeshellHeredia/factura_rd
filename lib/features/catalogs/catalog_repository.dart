import '../../core/api/api_failure.dart';
import '../../core/api/catalog_code.dart';
import '../../core/api/page_result.dart';
import '../../core/api/private_api.dart';

class CatalogOption {
  const CatalogOption({required this.code, required this.name});

  factory CatalogOption.fromJson(
    Map<String, dynamic> json, {
    required String catalog,
  }) {
    final code = normalizeCatalogCode(catalog, json['codigo']);
    final name = json['nombre'];
    if (code == null || name is! String || name.trim().isEmpty) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return CatalogOption(code: code, name: name);
  }
  final String code, name;
}

class CatalogRepository {
  CatalogRepository(this.api);
  final PrivateApi api;
  final Map<String, List<CatalogOption>> _cache = {};

  Future<List<CatalogOption>> get(String name, {String? province}) async {
    final cacheKey = '$name:${province ?? ''}';
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey]!;
    final result = await api.requestPrivate(
      method: 'GET',
      path: '/apix/catalogos/${Uri.encodeComponent(name)}',
      query: province == null ? null : {'provincia': province},
    );
    requireOk(result);
    if (requireString(result, 'catalogo') != name) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final items = requireList(result, 'items')
        .map((e) => CatalogOption.fromJson(requireObject(e), catalog: name))
        .toList();
    if (requireInt(result, 'total') != items.length) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    if (items.map((item) => item.code).toSet().length != items.length) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    _cache[cacheKey] = items;
    return items;
  }

  void clear() => _cache.clear();
}

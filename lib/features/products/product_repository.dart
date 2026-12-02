import '../../core/api/api_failure.dart';
import '../../core/api/page_result.dart';
import '../../core/api/private_api.dart';

class Product {
  Product.fromJson(Map<String, dynamic> json)
    : id = requireString(json, 'id'),
      name = requireString(json, 'nombre'),
      price = requireNumber(json, 'precio').toDouble(),
      code = optionalString(json, 'codigo'),
      description = optionalString(json, 'descripcion'),
      category = optionalString(json, 'categoria'),
      taxRate = optionalInt(json, 'tasa_itbis'),
      unitCode = optionalInt(json, 'unidad_medida'),
      goodsServiceCode = optionalInt(json, 'bien_servicio'),
      active = optionalBool(json, 'activo');
  final String id, name;
  final double price;
  final String? code, description, category;
  final int? taxRate, unitCode, goodsServiceCode;
  final bool? active;
}

class ProductDraft {
  const ProductDraft({
    required this.name,
    required this.price,
    required this.taxRate,
    required this.unitCode,
    required this.goodsServiceCode,
    required this.active,
    this.code,
    this.description,
    this.category,
    this.imageUrl,
  });
  final String name;
  final double price;
  final int taxRate, unitCode, goodsServiceCode;
  final bool active;
  final String? code, description, category, imageUrl;

  Map<String, dynamic> toJson() => {
    'nombre': name.trim(),
    'precio': price,
    'tasa_itbis': taxRate,
    'unidad_medida': unitCode,
    'bien_servicio': goodsServiceCode,
    'activo': active,
    if (code != null) 'codigo': code!.trim(),
    if (description != null) 'descripcion': description!.trim(),
    if (category != null) 'categoria': category!.trim(),
    if (imageUrl != null) 'imagen_url': imageUrl!.trim(),
  };
}

class ProductRepository {
  ProductRepository(this.api);
  final PrivateApi api;

  Future<PageResult<Product>> list({
    String query = '',
    int page = 1,
    int pageSize = 20,
  }) async {
    final result = await api.requestPrivate(
      method: 'GET',
      path: '/apix/productos',
      query: {'q': query, 'pagina': page, 'por_pagina': pageSize},
    );
    requireOk(result);
    requireList(result, 'categorias');
    return PageResult(
      items: requireList(
        result,
        'productos',
      ).map((e) => Product.fromJson(requireObject(e))).toList(),
      total: requireNonNegativeInt(result, 'total'),
      page: requirePositiveInt(result, 'pagina'),
      pageSize: requirePositiveInt(result, 'por_pagina'),
    );
  }

  Future<Product> get(String id) async {
    final result = await api.requestPrivate(
      method: 'GET',
      path: '/apix/productos/${Uri.encodeComponent(id)}',
    );
    requireOk(result);
    return Product.fromJson(requireObject(result['producto']));
  }

  Future<Product> create(ProductDraft draft) async {
    try {
      final result = await api.requestPrivate(
        method: 'POST',
        path: '/apix/productos',
        data: draft.toJson(),
      );
      requireOk(result);
      return Product.fromJson(requireObject(result['producto']));
    } on ApiFailure catch (error) {
      throw mutationFailure(error);
    }
  }

  Future<void> update(String id, ProductDraft draft) async {
    try {
      final result = await api.requestPrivate(
        method: 'PUT',
        path: '/apix/productos/${Uri.encodeComponent(id)}',
        data: draft.toJson(),
      );
      requireOk(result);
    } on ApiFailure catch (error) {
      throw mutationFailure(error);
    }
  }

  Future<void> delete(String id) async {
    try {
      final result = await api.requestPrivate(
        method: 'DELETE',
        path: '/apix/productos/${Uri.encodeComponent(id)}',
      );
      requireOk(result);
    } on ApiFailure catch (error) {
      throw mutationFailure(error);
    }
  }
}

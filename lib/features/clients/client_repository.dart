import '../../core/api/api_failure.dart';
import '../../core/api/page_result.dart';
import '../../core/api/private_api.dart';

class Client {
  Client.fromJson(Map<String, dynamic> json)
    : id = requireString(json, 'id'),
      name = requireString(json, 'nombre'),
      rnc = optionalString(json, 'rnc'),
      tradeName = optionalString(json, 'nombre_comercial'),
      phone = optionalString(json, 'telefono'),
      email = optionalString(json, 'correo'),
      address = optionalString(json, 'direccion'),
      province = optionalString(json, 'provincia'),
      municipality = optionalString(json, 'municipio'),
      latitude = optionalDouble(json, 'latitud'),
      longitude = optionalDouble(json, 'longitud'),
      notes = optionalString(json, 'notas');

  final String id, name;
  final String? rnc,
      tradeName,
      phone,
      email,
      address,
      province,
      municipality,
      notes;
  final double? latitude, longitude;
}

class ClientDraft {
  const ClientDraft({
    required this.name,
    this.rnc,
    this.tradeName,
    this.phone,
    this.email,
    this.address,
    this.province,
    this.municipality,
    this.latitude,
    this.longitude,
    this.clearLatitude = false,
    this.clearLongitude = false,
    this.notes,
  });
  final String name;
  final String? rnc,
      tradeName,
      phone,
      email,
      address,
      province,
      municipality,
      notes;
  final double? latitude, longitude;
  final bool clearLatitude, clearLongitude;

  Map<String, dynamic> toJson() => {
    'nombre': name.trim(),
    if (rnc != null) 'rnc': rnc!.trim(),
    if (tradeName != null) 'nombre_comercial': tradeName!.trim(),
    if (phone != null) 'telefono': phone!.trim(),
    if (email != null) 'correo': email!.trim(),
    if (address != null) 'direccion': address!.trim(),
    if (province != null) 'provincia': province,
    if (municipality != null) 'municipio': municipality,
    if (latitude != null || clearLatitude) 'latitud': latitude,
    if (longitude != null || clearLongitude) 'longitud': longitude,
    if (notes != null) 'notas': notes!.trim(),
  };
}

class Taxpayer {
  Taxpayer.fromJson(Map<String, dynamic> json)
    : rnc = requireString(json, 'rnc'),
      name = requireString(json, 'nombre'),
      tradeName = json['nombre_comercial'] as String?,
      category = json['categoria'] as String?,
      paymentRegime = json['regimen_pagos'] as String?,
      status = json['estado'] as String?,
      activity = json['actividad_economica'] as String?,
      electronicInvoicer = json['facturador_electronico'] as String?;
  final String rnc, name;
  final String? tradeName,
      category,
      paymentRegime,
      status,
      activity,
      electronicInvoicer;
}

class ClientRepository {
  ClientRepository(this.api);
  final PrivateApi api;

  Future<PageResult<Client>> list({
    String query = '',
    int page = 1,
    int pageSize = 20,
  }) async {
    final result = await api.requestPrivate(
      method: 'GET',
      path: '/apix/clientes',
      query: {'q': query, 'pagina': page, 'por_pagina': pageSize},
    );
    requireOk(result);
    return PageResult(
      items: requireList(
        result,
        'clientes',
      ).map((e) => Client.fromJson(requireObject(e))).toList(),
      total: requireNonNegativeInt(result, 'total'),
      page: requirePositiveInt(result, 'pagina'),
      pageSize: requirePositiveInt(result, 'por_pagina'),
    );
  }

  Future<Client> get(String id) async {
    final result = await api.requestPrivate(
      method: 'GET',
      path: '/apix/clientes/${Uri.encodeComponent(id)}',
    );
    requireOk(result);
    return Client.fromJson(requireObject(result['cliente']));
  }

  Future<Client> create(ClientDraft draft) async {
    try {
      final result = await api.requestPrivate(
        method: 'POST',
        path: '/apix/clientes',
        data: draft.toJson(),
      );
      requireOk(result);
      return Client.fromJson(requireObject(result['cliente']));
    } on ApiFailure catch (error) {
      throw mutationFailure(error);
    }
  }

  Future<void> update(String id, ClientDraft draft) async {
    try {
      final result = await api.requestPrivate(
        method: 'PUT',
        path: '/apix/clientes/${Uri.encodeComponent(id)}',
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
        path: '/apix/clientes/${Uri.encodeComponent(id)}',
      );
      requireOk(result);
    } on ApiFailure catch (error) {
      throw mutationFailure(error);
    }
  }

  Future<Taxpayer> lookupRnc(String rnc) async {
    if (!RegExp(r'^\d{9}(\d{2})?$').hasMatch(rnc)) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    final result = await api.requestPrivate(
      method: 'GET',
      path: '/apix/rnc/$rnc',
    );
    requireOk(result);
    return Taxpayer.fromJson(requireObject(result['contribuyente']));
  }
}

import 'package:flutter/foundation.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/page_result.dart';
import '../../core/api/private_api.dart';
import 'invoice_models.dart';

class HistoryInvoice {
  HistoryInvoice.fromJson(Map<String, dynamic> json)
    : id = requireString(json, 'id'),
      type = requireString(json, 'tipo_ecf'),
      ncf = optionalString(json, 'ncf'),
      date = optionalString(json, 'fecha_emision'),
      total = json['total'] is num ? (json['total'] as num).toDouble() : null,
      dgiiStatus = optionalString(json, 'estado_dgii'),
      dgiiMessage = optionalString(json, 'mensaje_dgii'),
      receiver = json['receptor'] is Map
          ? optionalString(requireObject(json['receptor']), 'razon_social')
          : null,
      location = _location(json['ubicacion']),
      items = json['items'] is List
          ? requireList(
              json,
              'items',
            ).map((e) => HistoryLine.fromJson(requireObject(e))).toList()
          : const [] {
    if (id.isEmpty ||
        !{'31', '32', '33', '34', '44', '45'}.contains(type) ||
        (dgiiStatus != null && !dgiiStatuses.contains(dgiiStatus)) ||
        (total != null && (!total!.isFinite || total! < 0))) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
  }

  final String id, type;
  final String? ncf, date, dgiiStatus, dgiiMessage, receiver;
  final double? total;
  final GeoPoint? location;
  final List<HistoryLine> items;

  static GeoPoint? _location(Object? raw) {
    if (raw is! Map) return null;
    final map = requireObject(raw);
    final lat = map['latitud'], lon = map['longitud'];
    if (lat is! num || lon is! num) return null;
    final point = GeoPoint(lat.toDouble(), lon.toDouble());
    return point.isValid ? point : null;
  }
}

class HistoryLine {
  HistoryLine.fromJson(Map<String, dynamic> json)
    : description = optionalString(json, 'descripcion'),
      quantity = _number(json['cantidad']),
      unitPrice = _number(json['precio_unitario']),
      discount = _number(json['descuento']),
      tax = _number(json['itbis']),
      subtotal = _number(json['subtotal']);
  final String? description;
  final double? quantity, unitPrice, discount, tax, subtotal;
  static double? _number(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : null;
}

class HistoryPageResult {
  const HistoryPageResult(this.items, this.page, this.total);
  final List<HistoryInvoice> items;
  final int page, total;
}

enum ShareLinkFailureStage { contract, url }

class ShareLinkFailure extends ApiFailure {
  const ShareLinkFailure(this.stage) : super(ApiFailureKind.uncertain);
  final ShareLinkFailureStage stage;
}

class InvoiceShareLink {
  const InvoiceShareLink._(this.url, this.expiresAt);

  factory InvoiceShareLink.fromJson(Map<String, dynamic> json) {
    final url = json['url'];
    final expiresAt = json['expira'];
    if (url is! String ||
        url.isEmpty ||
        expiresAt is! String ||
        DateTime.tryParse(expiresAt) == null) {
      throw const ShareLinkFailure(ShareLinkFailureStage.contract);
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !url.startsWith('https://factura.ia3x.com/apix/archivos/') ||
        RegExp(r'[\s\x00-\x1f\x7f\\]').hasMatch(url) ||
        uri.scheme != 'https' ||
        uri.host != 'factura.ia3x.com' ||
        uri.authority != 'factura.ia3x.com' ||
        uri.hasPort ||
        uri.pathSegments.length != 3 ||
        uri.pathSegments[0] != 'apix' ||
        uri.pathSegments[1] != 'archivos' ||
        uri.pathSegments[2].isEmpty ||
        uri.pathSegments[2] == '.' ||
        uri.pathSegments[2] == '..' ||
        RegExp(r'[\s\x00-\x1f\x7f/\\%]').hasMatch(uri.pathSegments[2]) ||
        uri.userInfo.isNotEmpty ||
        uri.fragment.isNotEmpty ||
        uri.query.isNotEmpty) {
      throw const ShareLinkFailure(ShareLinkFailureStage.url);
    }
    return InvoiceShareLink._(url, expiresAt);
  }
  final String url, expiresAt;
}

class InvoiceHistoryRepository {
  InvoiceHistoryRepository(
    this.api, {
    PrivateBinaryApi? binary,
    void Function(String)? diagnostics,
  }) : binary = binary ?? api as PrivateBinaryApi,
       diagnostics = diagnostics ?? (kDebugMode ? debugPrint : null);
  final PrivateApi api;
  final PrivateBinaryApi binary;
  final void Function(String)? diagnostics;

  void recordShareStage(String stage) {
    if (kDebugMode) {
      diagnostics?.call('H4 POST /facturas/{id}/compartir etapa=$stage');
    }
  }

  Future<HistoryPageResult> list({int page = 1, String? type}) async {
    if (page < 1 ||
        (type != null &&
            !{'31', '32', '33', '34', '44', '45'}.contains(type))) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    final response = await api.requestPrivate(
      method: 'GET',
      path: '/apix/facturas',
      query: {'pagina': page, 'por_pagina': 50, 'tipo_ecf': ?type},
    );
    requireOk(response);
    final actualPage = requirePositiveInt(response, 'pagina');
    final total = requireNonNegativeInt(response, 'total');
    if (actualPage != page) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final items = requireList(
      response,
      'facturas',
    ).map((e) => HistoryInvoice.fromJson(requireObject(e))).toList();
    if (items.length > 50 || (page == 1 && items.isEmpty && total > 0)) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return HistoryPageResult(items, page, total);
  }

  Future<HistoryInvoice> detail(String id) async {
    if (id.isEmpty) throw const ApiFailure(ApiFailureKind.invalidRequest);
    final response = await api.requestPrivate(
      method: 'GET',
      path: '/apix/facturas/${Uri.encodeComponent(id)}',
    );
    requireOk(response);
    final invoice = HistoryInvoice.fromJson(requireObject(response['factura']));
    if (invoice.id != id) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return invoice;
  }

  Future<List<HistoryInvoice>> allForMap({String? type}) async {
    final found = <HistoryInvoice>[];
    final seen = <String>{};
    int? total;
    for (var page = 1; page <= 1000; page++) {
      final result = await list(page: page, type: type);
      if (total != null && total != result.total) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      total ??= result.total;
      if (result.items.isEmpty && found.length < total) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      for (final invoice in result.items) {
        if (!seen.add(invoice.id)) {
          throw const ApiFailure(ApiFailureKind.invalidResponse);
        }
        found.add(invoice);
      }
      if (found.length > total) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      if (found.length == total) return found;
    }
    throw const ApiFailure(ApiFailureKind.invalidResponse);
  }

  Future<InvoiceStatus> status(String id) async {
    final response = await api.requestPrivate(
      method: 'GET',
      path: '/apix/facturas/${Uri.encodeComponent(id)}/estado',
    );
    requireOk(response);
    return InvoiceStatus.fromJson(response);
  }

  Future<Uint8List> pdf(String id) async {
    final bytes = await binary.requestPrivateBytes(
      '/apix/facturas/${Uri.encodeComponent(id)}/pdf',
    );
    if (bytes.length < 9 ||
        bytes.length > 20 * 1024 * 1024 ||
        String.fromCharCodes(bytes.take(5)) != '%PDF-' ||
        !String.fromCharCodes(
          bytes.skip(bytes.length > 1024 ? bytes.length - 1024 : 0),
        ).contains('%%EOF')) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return bytes;
  }

  Future<InvoiceShareLink> createShareLink(String id) async {
    late final Map<String, dynamic> response;
    try {
      response = await api.requestPrivate(
        method: 'POST',
        path: '/apix/facturas/${Uri.encodeComponent(id)}/compartir',
        data: {'horas': 24},
      );
    } on ApiFailure catch (failure) {
      recordShareStage(
        failure.statusCode != null &&
                failure.statusCode! >= 200 &&
                failure.statusCode! < 300
            ? 'cuerpo_http_invalido'
            : 'peticion_api_fallida',
      );
      rethrow;
    }
    recordShareStage('cuerpo_http_aceptado');
    try {
      if (response['ok'] != true) {
        throw const ShareLinkFailure(ShareLinkFailureStage.contract);
      }
      final link = InvoiceShareLink.fromJson(response);
      recordShareStage('contrato_parseado');
      recordShareStage('url_valida');
      return link;
    } on ShareLinkFailure catch (failure) {
      recordShareStage(
        failure.stage == ShareLinkFailureStage.contract
            ? 'contrato_no_interpretable'
            : 'url_invalida',
      );
      rethrow;
    }
  }
}

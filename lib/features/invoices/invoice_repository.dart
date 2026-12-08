import '../../core/api/api_failure.dart';
import '../../core/api/page_result.dart';
import '../../core/api/private_api.dart';
import 'invoice_models.dart';

class InvoiceRepository {
  InvoiceRepository(this.api);
  final PrivateApi api;

  Future<InvoiceCalculation> calculate(InvoiceDraft draft) async {
    final response = await api.requestPrivate(
      method: 'POST',
      path: '/apix/facturas/calcular',
      data: draft.calculationPayload(),
    );
    requireOk(response);
    final calculation = InvoiceCalculation.fromJson(
      requireObject(response['calculo']),
    );
    if (calculation.type != draft.type) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return calculation;
  }

  Future<IssuedInvoice> issue(InvoiceDraft draft) async {
    final payload = draft.issuePayload();
    try {
      final response = await api.requestPrivate(
        method: 'POST',
        path: '/apix/facturas',
        data: payload,
      );
      requireOk(response);
      final invoice = IssuedInvoice.fromJson(
        requireObject(response['factura']),
      );
      if (invoice.uid != draft.uid || invoice.type != draft.type) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      return invoice;
    } on ApiFailure catch (e) {
      if ((e.statusCode == 422 && e.kind == ApiFailureKind.validation) ||
          (e.statusCode == 429 && e.kind == ApiFailureKind.rateLimited)) {
        rethrow;
      }
      throw const ApiFailure(ApiFailureKind.uncertain);
    }
  }

  Future<InvoiceStatus> status(String id) async {
    final response = await api.requestPrivate(
      method: 'GET',
      path: '/apix/facturas/${Uri.encodeComponent(id)}/estado',
    );
    requireOk(response);
    return InvoiceStatus.fromJson(response);
  }

  Future<IssuedInvoice> get(String id) async {
    final response = await api.requestPrivate(
      method: 'GET',
      path: '/apix/facturas/${Uri.encodeComponent(id)}',
    );
    requireOk(response);
    return IssuedInvoice.fromJson(requireObject(response['factura']));
  }

  /// Lectura paginada documentada; solo una coincidencia exacta de UID identifica el intento.
  Future<String?> findIdByUid(String uid) async {
    if (uid.isEmpty || uid.length > 40) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    int? expectedTotal;
    var received = 0;
    String? matchingId;
    final seenIds = <String>{};
    for (var page = 1; page <= 1000; page++) {
      final response = await api.requestPrivate(
        method: 'GET',
        path: '/apix/facturas',
        query: {'pagina': page, 'por_pagina': 100},
      );
      requireOk(response);
      final total = requireNonNegativeInt(response, 'total');
      final actualPage = requirePositiveInt(response, 'pagina');
      if (actualPage != page ||
          (expectedTotal != null && expectedTotal != total)) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      expectedTotal ??= total;
      final list = requireList(response, 'facturas');
      if (list.isEmpty && received < total) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      for (final raw in list) {
        final invoice = requireObject(raw);
        final id = requireString(invoice, 'id');
        final itemUid = requireString(invoice, 'uid');
        if (id.isEmpty || !seenIds.add(id)) {
          throw const ApiFailure(ApiFailureKind.invalidResponse);
        }
        if (itemUid == uid) {
          if (matchingId != null && matchingId != id) {
            throw const ApiFailure(ApiFailureKind.ambiguous);
          }
          matchingId = id;
        }
      }
      received += list.length;
      if (received > total) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      if (received == total) return matchingId;
    }
    throw const ApiFailure(ApiFailureKind.invalidResponse);
  }
}

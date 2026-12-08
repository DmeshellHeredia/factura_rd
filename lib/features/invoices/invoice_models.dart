import '../../core/api/api_failure.dart';
import '../../core/api/page_result.dart';

const _badRequest = ApiFailure(ApiFailureKind.invalidRequest);
const _badResponse = ApiFailure(ApiFailureKind.invalidResponse);

class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude, longitude;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      (latitude != 0 || longitude != 0);
}

class InvoiceItemInput {
  const InvoiceItemInput.product({
    required this.productId,
    required this.quantity,
    this.discount = 0,
  }) : description = null,
       unitPrice = null,
       taxRate = null,
       goodsService = null,
       unitCode = null;

  const InvoiceItemInput.manual({
    required this.description,
    required this.quantity,
    required this.unitPrice,
    required this.taxRate,
    required this.goodsService,
    required this.unitCode,
    this.discount = 0,
  }) : productId = null;

  final String? productId, description;
  final double quantity, discount;
  final double? unitPrice;
  final int? taxRate, goodsService, unitCode;

  Map<String, dynamic> toJson() {
    if (!quantity.isFinite ||
        quantity <= 0 ||
        !discount.isFinite ||
        discount < 0) {
      throw _badRequest;
    }
    if (productId != null) {
      if (productId!.trim().isEmpty) throw _badRequest;
      return {
        'producto_id': productId,
        'cantidad': quantity,
        'descuento': discount,
      };
    }
    if (description == null ||
        description!.trim().isEmpty ||
        unitPrice == null ||
        !unitPrice!.isFinite ||
        unitPrice! < 0 ||
        ![18, 16, 0].contains(taxRate) ||
        ![1, 2].contains(goodsService) ||
        unitCode == null ||
        unitCode! <= 0) {
      throw _badRequest;
    }
    return {
      'descripcion': description!.trim(),
      'cantidad': quantity,
      'precio_unitario': unitPrice,
      'tasa_itbis': taxRate,
      'bien_servicio': goodsService,
      'unidad_medida': unitCode,
      'descuento': discount,
    };
  }
}

class InvoiceDraft {
  const InvoiceDraft({
    required this.type,
    required this.items,
    this.clientId,
    this.clientDisplayName,
    this.receiverRnc,
    this.receiverName,
    this.location,
    this.uid,
  });
  final String type;
  final List<InvoiceItemInput> items;
  final String? clientId, clientDisplayName, receiverRnc, receiverName, uid;
  final GeoPoint? location;

  Map<String, dynamic> calculationPayload() {
    if (!['31', '32'].contains(type) || items.isEmpty) throw _badRequest;
    if (type == '31' &&
        (clientId == null || clientId!.trim().isEmpty) &&
        !(RegExp(r'^\d{9}(\d{2})?$').hasMatch(receiverRnc ?? '') &&
            (receiverName?.trim().isNotEmpty ?? false))) {
      throw _badRequest;
    }
    return {
      'tipo_ecf': type,
      if (clientId != null) 'cliente_id': clientId,
      if (receiverRnc != null) 'rnc_receptor': receiverRnc,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }

  Map<String, dynamic> issuePayload() {
    final payload = calculationPayload();
    if (location == null ||
        !location!.isValid ||
        uid == null ||
        uid!.trim().isEmpty ||
        uid!.length > 40) {
      throw _badRequest;
    }
    return {
      ...payload,
      if (receiverName != null) 'razon_social_receptor': receiverName,
      'latitud': location!.latitude,
      'longitud': location!.longitude,
      'uid': uid,
    };
  }
}

class InvoiceCalculation {
  InvoiceCalculation.fromJson(Map<String, dynamic> json)
    : type = requireString(json, 'tipo_ecf'),
      itemCount = requireNonNegativeInt(json, 'cantidad_items'),
      discounts = requireNumber(json, 'descuentos').toDouble(),
      taxable18 = requireNumber(json, 'gravado_18').toDouble(),
      taxable16 = requireNumber(json, 'gravado_16').toDouble(),
      exempt = requireNumber(json, 'exento').toDouble(),
      subtotal = requireNumber(json, 'subtotal').toDouble(),
      tax18 = requireNumber(json, 'itbis_18').toDouble(),
      tax16 = requireNumber(json, 'itbis_16').toDouble(),
      totalTax = requireNumber(json, 'total_itbis').toDouble(),
      total = requireNumber(json, 'total').toDouble(),
      dgiiDelivery = requireString(json, 'envio_dgii'),
      validToIssue = json['valida_para_emitir'] == true,
      warnings = requireList(json, 'avisos').map((e) {
        if (e is! String) throw _badResponse;
        return e;
      }).toList() {
    if (json['valida_para_emitir'] is! bool) throw _badResponse;
  }

  final String type, dgiiDelivery;
  final int itemCount;
  final double discounts,
      taxable18,
      taxable16,
      exempt,
      subtotal,
      tax18,
      tax16,
      totalTax,
      total;
  final bool validToIssue;
  final List<String> warnings;
}

const dgiiStatuses = {'enviado', 'aceptado', 'aceptado_obs', 'rechazado'};

class IssuedInvoice {
  IssuedInvoice.fromJson(Map<String, dynamic> json)
    : id = requireString(json, 'id'),
      uid = requireString(json, 'uid'),
      type = requireString(json, 'tipo_ecf'),
      ncf = requireString(json, 'ncf'),
      total = requireNumber(json, 'total').toDouble(),
      dgiiStatus = requireString(json, 'estado_dgii') {
    if (id.isEmpty ||
        uid.isEmpty ||
        !['31', '32'].contains(type) ||
        !dgiiStatuses.contains(dgiiStatus)) {
      throw _badResponse;
    }
  }

  final String id, uid, type, ncf, dgiiStatus;
  final double total;
  bool get isFinal => dgiiStatus != 'enviado';
}

class InvoiceStatus {
  InvoiceStatus.fromJson(Map<String, dynamic> json)
    : ncf = requireString(json, 'ncf'),
      trackId = optionalString(json, 'track_id'),
      dgiiStatus = requireString(json, 'estado_dgii'),
      name = requireString(json, 'nombre_estado'),
      changed = json['cambio'] == true,
      isFinal = json['es_final'] == true,
      message = optionalString(json, 'mensaje_dgii'),
      checkedAt = optionalString(json, 'consultado_en'),
      suggestion = optionalString(json, 'sugerencia') {
    if (!dgiiStatuses.contains(dgiiStatus) ||
        json['cambio'] is! bool ||
        json['es_final'] is! bool) {
      throw _badResponse;
    }
  }
  final String ncf, dgiiStatus, name;
  final String? trackId, message, suggestion, checkedAt;
  final bool changed, isFinal;
}

import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/invoices/invoice_models.dart';
import 'package:factura_rd/features/invoices/invoice_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final product = InvoiceItemInput.product(
    productId: 'p-1',
    quantity: 2.5,
    discount: 5,
  );

  test('31 usa cliente y producto, GPS real y uid estable en emisión', () {
    final draft = InvoiceDraft(
      type: '31',
      clientId: 'c-1',
      items: [product],
      location: const GeoPoint(18.5, -69.9),
      uid: 'intento-1',
    );
    expect(draft.calculationPayload(), {
      'tipo_ecf': '31',
      'cliente_id': 'c-1',
      'items': [
        {'producto_id': 'p-1', 'cantidad': 2.5, 'descuento': 5.0},
      ],
    });
    expect(draft.issuePayload(), {
      'tipo_ecf': '31',
      'cliente_id': 'c-1',
      'items': [
        {'producto_id': 'p-1', 'cantidad': 2.5, 'descuento': 5.0},
      ],
      'latitud': 18.5,
      'longitud': -69.9,
      'uid': 'intento-1',
    });
  });

  test('32 permite línea manual decimal y conserva tipo fiscal', () {
    final draft = InvoiceDraft(
      type: '32',
      items: [
        InvoiceItemInput.manual(
          description: 'Servicio',
          quantity: 1.5,
          unitPrice: 80.25,
          taxRate: 0,
          goodsService: 2,
          unitCode: 47,
          discount: 3.75,
        ),
      ],
    );
    expect(draft.calculationPayload(), {
      'tipo_ecf': '32',
      'items': [
        {
          'descripcion': 'Servicio',
          'cantidad': 1.5,
          'precio_unitario': 80.25,
          'tasa_itbis': 0,
          'bien_servicio': 2,
          'unidad_medida': 47,
          'descuento': 3.75,
        },
      ],
    });
  });

  test(
    'tasa 16 conserva entero y el cálculo usa ITBIS 16 del servidor',
    () async {
      final draft = InvoiceDraft(
        type: '32',
        items: [
          InvoiceItemInput.manual(
            description: 'Servicio gravado',
            quantity: 2,
            unitPrice: 50.5,
            taxRate: 16,
            goodsService: 2,
            unitCode: 47,
            discount: 1.25,
          ),
        ],
      );
      final line = (draft.calculationPayload()['items'] as List).single as Map;
      expect(line['tasa_itbis'], 16);
      expect(line['precio_unitario'], 50.5);
      expect(line['descuento'], 1.25);
      final api = FakePrivateApi()
        ..answers.add({
          'ok': true,
          'calculo': {
            ...calculationBody(),
            'gravado_18': 0,
            'itbis_18': 0,
            'gravado_16': 100,
            'itbis_16': 16,
            'subtotal': 100,
            'descuentos': 1.25,
            'total_itbis': 16,
            'total': 116,
            'valida_para_emitir': false,
          },
        });
      final calculation = await InvoiceRepository(api).calculate(draft);
      expect(calculation.tax16, 16);
      expect(calculation.total, 116);
      expect(calculation.validToIssue, isFalse);
    },
  );

  test('31 sin receptor y coordenadas inválidas bloquean payload', () {
    expect(
      () => InvoiceDraft(type: '31', items: [product]).calculationPayload(),
      throwsA(isA<ApiFailure>()),
    );
    expect(
      () => InvoiceDraft(
        type: '32',
        items: [product],
        location: const GeoPoint(0, 0),
        uid: 'intento-1',
      ).issuePayload(),
      throwsA(isA<ApiFailure>()),
    );
    expect(
      () => InvoiceDraft(
        type: '32',
        items: [product],
        location: const GeoPoint(91, 0),
        uid: 'intento-1',
      ).issuePayload(),
      throwsA(isA<ApiFailure>()),
    );
  });

  test('calcular usa ruta privada y conserva totales del servidor', () async {
    final api = FakePrivateApi()
      ..answers.add({'ok': true, 'calculo': calculationBody()});
    final result = await InvoiceRepository(api)
        .calculate(InvoiceDraft(type: '32', items: [product]));
    expect(api.calls.single.method, 'POST');
    expect(api.calls.single.path, '/apix/facturas/calcular');
    expect(api.calls.single.data?['latitud'], isNull);
    expect(result.total, 264.37);
    expect(result.tax18, 40.37);
    expect(result.validToIssue, isTrue);
    expect(result.warnings, ['Revisar receptor']);
  });

  test(
    'emisión 201 devuelve estado enviado sin asumir aceptación DGII',
    () async {
      final api = FakePrivateApi()
        ..answers.add({'ok': true, 'factura': issuedBody(status: 'enviado')});
      final result = await InvoiceRepository(api).issue(
        InvoiceDraft(
          type: '31',
          clientId: 'c-1',
          items: [product],
          location: const GeoPoint(18.5, -69.9),
          uid: 'intento-1',
        ),
      );
      expect(api.calls.single.path, '/apix/facturas');
      expect(api.calls.single.data?['uid'], 'intento-1');
      expect(result.dgiiStatus, 'enviado');
      expect(result.isFinal, isFalse);
    },
  );

  test('502/503 y respuesta 2xx incompleta dejan emisión incierta', () async {
    final api = FakePrivateApi()
      ..answers.addAll([
        const ApiFailure(ApiFailureKind.server),
        const ApiFailure(ApiFailureKind.server),
        {
          'ok': true,
          'factura': {'id': 7},
        },
      ]);
    final repo = InvoiceRepository(api);
    final draft = InvoiceDraft(
      type: '32',
      items: [product],
      location: const GeoPoint(18.5, -69.9),
      uid: 'intento-1',
    );
    for (var i = 0; i < 3; i++) {
      await expectLater(
        repo.issue(draft),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.kind,
            'kind',
            ApiFailureKind.uncertain,
          ),
        ),
      );
    }
    expect(api.calls.length, 3);
  });

  test('422 confirmado se conserva como validación', () async {
    final api = FakePrivateApi()
      ..answers.add(
        const ApiFailure(ApiFailureKind.validation, statusCode: 422),
      );
    await expectLater(
      InvoiceRepository(api).issue(
        InvoiceDraft(
          type: '32',
          items: [product],
          location: const GeoPoint(18.5, -69.9),
          uid: 'intento-1',
        ),
      ),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.validation,
        ),
      ),
    );
  });

  test('solo 422/429 documentados liberan intento; HTTP desconocidos son inciertos', () async {
    final draft = InvoiceDraft(
      type: '32',
      items: [product],
      location: const GeoPoint(18.5, -69.9),
      uid: 'intento-1',
    );
    for (final status in [301, 400, 401, 403, 404, 408, 409, 502, 503]) {
      final api = FakePrivateApi()
        ..answers.add(
          ApiFailure(
            status == 401
                ? ApiFailureKind.unauthorized
                : status >= 500
                ? ApiFailureKind.server
                : ApiFailureKind.unexpected,
            statusCode: status,
          ),
        );
      await expectLater(
        InvoiceRepository(api).issue(draft),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.kind,
            'kind',
            ApiFailureKind.uncertain,
          ),
        ),
      );
      expect(api.calls.single.path, '/apix/facturas');
    }
    for (final status in [422, 429]) {
      final kind = status == 422
          ? ApiFailureKind.validation
          : ApiFailureKind.rateLimited;
      final api = FakePrivateApi()
        ..answers.add(ApiFailure(kind, statusCode: status));
      await expectLater(
        InvoiceRepository(api).issue(draft),
        throwsA(isA<ApiFailure>().having((e) => e.kind, 'kind', kind)),
      );
    }
  });

  test(
    'paginación corta recorre todos los elementos hasta hallar UID',
    () async {
      final api = FakePrivateApi()
        ..answers.addAll([
          {
            'ok': true,
            'total': 3,
            'pagina': 1,
            'facturas': [
              {'id': 'f1', 'uid': 'otro1'},
            ],
          },
          {
            'ok': true,
            'total': 3,
            'pagina': 2,
            'facturas': [
              {'id': 'f2', 'uid': 'otro2'},
            ],
          },
          {
            'ok': true,
            'total': 3,
            'pagina': 3,
            'facturas': [
              {'id': 'f3', 'uid': 'buscado'},
            ],
          },
        ]);
      expect(await InvoiceRepository(api).findIdByUid('buscado'), 'f3');
      expect(api.calls.length, 3);
    },
  );

  test('varias facturas distintas con mismo UID son ambiguas', () async {
    final api = FakePrivateApi()
      ..answers.add({
        'ok': true,
        'total': 2,
        'pagina': 1,
        'facturas': [
          {'id': 'f1', 'uid': 'buscado'},
          {'id': 'f2', 'uid': 'buscado'},
        ],
      });
    await expectLater(
      InvoiceRepository(api).findIdByUid('buscado'),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.ambiguous,
        ),
      ),
    );
  });

  test('página repetida o faltante no prueba ausencia', () async {
    final repeated = FakePrivateApi()
      ..answers.addAll([
        {
          'ok': true,
          'total': 3,
          'pagina': 1,
          'facturas': [
            {'id': 'f1', 'uid': 'otro'},
          ],
        },
        {
          'ok': true,
          'total': 3,
          'pagina': 2,
          'facturas': [
            {'id': 'f1', 'uid': 'otro'},
          ],
        },
      ]);
    await expectLater(
      InvoiceRepository(repeated).findIdByUid('buscado'),
      throwsA(isA<ApiFailure>()),
    );
    final missing = FakePrivateApi()
      ..answers.addAll([
        {
          'ok': true,
          'total': 2,
          'pagina': 1,
          'facturas': [
            {'id': 'f1', 'uid': 'otro'},
          ],
        },
        {'ok': true, 'total': 2, 'pagina': 2, 'facturas': []},
      ]);
    await expectLater(
      InvoiceRepository(missing).findIdByUid('buscado'),
      throwsA(isA<ApiFailure>()),
    );
  });

  test('estado DGII interpreta final y rechaza estado desconocido', () async {
    final api = FakePrivateApi()
      ..answers.addAll([
        statusBody('aceptado_obs', true),
        statusBody('desconocido', false),
      ]);
    final repo = InvoiceRepository(api);
    final result = await repo.status('f-1');
    expect(api.calls.first.path, '/apix/facturas/f-1/estado');
    expect(result.isFinal, isTrue);
    expect(result.dgiiStatus, 'aceptado_obs');
    await expectLater(repo.status('f-1'), throwsA(isA<ApiFailure>()));
  });

  test(
    'estado real E32 final rechazado admite track y fecha ausentes',
    () async {
      final api = FakePrivateApi()
        ..answers.add({
          'ok': true,
          'ncf': 'NCF_SINTETICO',
          'estado_dgii': 'rechazado',
          'nombre_estado': 'Rechazado',
          'cambio': true,
          'es_final': true,
          'mensaje_dgii': 'Motivo fiscal de prueba',
        });
      final result = await InvoiceRepository(api).status('id-sintetico');
      expect(result.dgiiStatus, 'rechazado');
      expect(result.isFinal, isTrue);
      expect(result.trackId, isNull);
      expect(result.checkedAt, isNull);
      expect(result.message, 'Motivo fiscal de prueba');
    },
  );

  test(
    'recuperación por uid recorre páginas sin usar importe ambiguo',
    () async {
      final api = FakePrivateApi()
        ..answers.addAll([
          {
            'ok': true,
            'total': 101,
            'pagina': 1,
            'facturas': List.generate(
              100,
              (i) => {'id': 'f-$i', 'uid': 'otro-$i'},
            ),
          },
          {
            'ok': true,
            'total': 101,
            'pagina': 2,
            'facturas': [
              {'id': 'f-101', 'uid': 'intento-1'},
            ],
          },
        ]);
      final id = await InvoiceRepository(api).findIdByUid('intento-1');
      expect(id, 'f-101');
      expect(api.calls.map((call) => call.query), [
        {'pagina': 1, 'por_pagina': 100},
        {'pagina': 2, 'por_pagina': 100},
      ]);
    },
  );
}

Map<String, dynamic> calculationBody() => {
  'tipo_ecf': '32',
  'items': [
    {
      'descripcion': 'Ejemplo sintético',
      'cantidad': 1,
      'precio_unitario': 224,
      'descuento': 5,
      'tasa_itbis': 18,
      'subtotal': 224,
      'itbis': 40.37,
    },
  ],
  'cantidad_items': 1,
  'descuentos': 5,
  'gravado_18': 224,
  'gravado_16': 0,
  'exento': 0,
  'subtotal': 224,
  'itbis_18': 40.37,
  'itbis_16': 0,
  'total_itbis': 40.37,
  'total': 264.37,
  'envio_dgii': 'RFCE',
  'valida_para_emitir': true,
  'avisos': ['Revisar receptor'],
};

Map<String, dynamic> issuedBody({required String status}) => {
  'id': 'f-1',
  'uid': 'intento-1',
  'tipo_ecf': '31',
  'ncf': 'NCF_DE_PRUEBA',
  'total': 264.37,
  'estado_dgii': status,
};

Map<String, dynamic> statusBody(String status, bool isFinal) => {
  'ok': true,
  'ncf': 'NCF_DE_PRUEBA',
  'track_id': null,
  'estado_dgii': status,
  'nombre_estado': 'Estado de prueba',
  'cambio': true,
  'es_final': isFinal,
  'mensaje_dgii': null,
  'consultado_en': '2026-12-02T12:00:00Z',
  'sugerencia': null,
};

class Call {
  Call(this.method, this.path, this.query, this.data);
  final String method, path;
  final Map<String, dynamic>? query, data;
}

class FakePrivateApi extends ChangeNotifier implements PrivateApi {
  final answers = <Object>[];
  final calls = <Call>[];
  @override
  bool get canAccessPrivateArea => true;
  @override
  int get sessionEpoch => 1;
  @override
  Future<Map<String, dynamic>> requestPrivate({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  }) async {
    calls.add(Call(method, path, query, data));
    final answer = answers.removeAt(0);
    if (answer is ApiFailure) throw answer;
    return answer as Map<String, dynamic>;
  }
}

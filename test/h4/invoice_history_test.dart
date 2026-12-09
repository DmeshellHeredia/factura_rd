import 'dart:convert';

import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/h4_contract_diagnostics.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/invoices/invoice_history_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('historial envía filtro oficial y conserva datos de listado', () async {
    final api = FakeHistoryApi()
      ..answers.add({
        'ok': true,
        'total': 1,
        'pagina': 1,
        'facturas': [record()],
      });
    final result = await InvoiceHistoryRepository(
      api,
      binary: api,
    ).list(type: '32');
    expect(api.paths.single, '/apix/facturas');
    expect(api.queries.single, {
      'pagina': 1,
      'por_pagina': 50,
      'tipo_ecf': '32',
    });
    expect(result.items.single.dgiiStatus, 'rechazado');
    expect(result.items.single.total, 590);
  });

  test(
    'mapa recorre páginas cortas y conserva solo ubicaciones válidas',
    () async {
      final api = FakeHistoryApi()
        ..answers.addAll([
          {
            'ok': true,
            'total': 2,
            'pagina': 1,
            'facturas': [record()],
          },
          {
            'ok': true,
            'total': 2,
            'pagina': 2,
            'facturas': [
              {...record(), 'id': 'f2', 'ubicacion': null},
            ],
          },
        ]);
      final all = await InvoiceHistoryRepository(api, binary: api).allForMap();
      expect(all.length, 2);
      expect(all.where((entry) => entry.location != null).length, 1);
      expect(api.queries.map((query) => query?['pagina']), [1, 2]);
    },
  );

  test(
    'detalle E32 rechazada tiene líneas y coordenadas almacenadas',
    () async {
      final api = FakeHistoryApi()
        ..answers.add({'ok': true, 'factura': record()});
      final invoice = await InvoiceHistoryRepository(
        api,
        binary: api,
      ).detail('f1');
      expect(invoice.items.single.quantity, 2);
      expect(invoice.location?.latitude, 18.5);
      expect(invoice.dgiiMessage, isNotNull);
      expect(api.paths.single, '/apix/facturas/f1');
    },
  );

  test('coordenadas inválidas no crean marcador', () {
    final invoice = HistoryInvoice.fromJson({
      ...record(),
      'ubicacion': {'latitud': 1000, 'longitud': -69},
    });
    expect(invoice.location, isNull);
  });

  test('estado H3.C final acepta fecha y track ausentes', () async {
    final api = FakeHistoryApi()
      ..answers.add({
        'ok': true,
        'ncf': 'NCF_SINTETICO',
        'estado_dgii': 'rechazado',
        'nombre_estado': 'Rechazado',
        'cambio': true,
        'es_final': true,
        'mensaje_dgii': 'Motivo sintético',
      });
    final status = await InvoiceHistoryRepository(
      api,
      binary: api,
    ).status('f1');
    expect(status.isFinal, isTrue);
    expect(status.checkedAt, isNull);
  });

  test('PDF exige cabecera y fin; no acepta HTML', () async {
    final api = FakeHistoryApi()
      ..bytes = Uint8List.fromList('%PDF-1.4\ncontenido\n%%EOF'.codeUnits);
    final repo = InvoiceHistoryRepository(api, binary: api);
    expect((await repo.pdf('f1')).length, greaterThan(9));
    api.bytes = Uint8List.fromList('<html>error</html>'.codeUnits);
    await expectLater(repo.pdf('f1'), throwsA(isA<ApiFailure>()));
  });

  test('enlace temporal solo acepta host y ruta oficiales', () async {
    final api = FakeHistoryApi()
      ..answers.add({
        'ok': true,
        'url': 'https://factura.ia3x.com/apix/archivos/token-sintetico',
        'expira': '2026-12-07T12:00:00Z',
      });
    final stages = <String>[];
    final link = await InvoiceHistoryRepository(
      api,
      binary: api,
      diagnostics: stages.add,
    ).createShareLink('f1');
    expect(link.url, contains('/archivos/'));
    expect(api.methods.single, 'POST');
    api.answers.add({
      'ok': true,
      'url': 'https://ejemplo.invalid/apix/archivos/token',
      'expira': '2026-12-07T12:00:00Z',
    });
    await expectLater(
      InvoiceHistoryRepository(
        api,
        binary: api,
        diagnostics: stages.add,
      ).createShareLink('f1'),
      throwsA(
        isA<ApiFailure>().having(
          (failure) => failure.kind,
          'kind',
          ApiFailureKind.uncertain,
        ),
      ),
    );
    expect(stages.join(' '), contains('etapa=url_invalida'));
    expect(stages.join(' '), isNot(contains('token-sintetico')));
  });

  test('H4.C acepta solo URL oficial decodificada y rechaza evasiones', () {
    const valid = 'https://factura.ia3x.com/apix/archivos/opaco_123';
    InvoiceShareLink parse(String url) => InvoiceShareLink.fromJson({
      'url': url,
      'expira': '2026-12-08T12:00:00Z',
    });
    expect(parse(valid).url, valid);
    final decoded = jsonDecode(
      r'{"url":"https:\/\/factura.ia3x.com\/apix\/archivos\/opaco_123","expira":"2026-12-08T12:00:00Z"}',
    ) as Map<String, dynamic>;
    expect(InvoiceShareLink.fromJson(decoded).url, valid);
    for (final bad in [
      'http://factura.ia3x.com/apix/archivos/x',
      '//factura.ia3x.com/apix/archivos/x',
      '/apix/archivos/x',
      'https://factura.ia3x.com.evil.test/apix/archivos/x',
      'https://sub.factura.ia3x.com/apix/archivos/x',
      'https://factura.ia3x.com:444/apix/archivos/x',
      'https://u@factura.ia3x.com/apix/archivos/x',
      'https://factura.ia3x.com/apix/archivos/',
      'https://factura.ia3x.com/apix/archivos/../x',
      'https://factura.ia3x.com/apix/archivos/%2e%2e',
      'https://factura.ia3x.com/apix/archivos/a%2Fb',
      'https://factura.ia3x.com/apix/archivos/a b',
      'https://factura.ia3x.com/apix/archivos/a\\b',
      'https://factura.ia3x.com/apix/archivos/a\n',
      'https://factura.ia3x.com/archivos/x',
      'https://factura.ia3x.com/apix/archivos/x?next=evil',
    ]) {
      expect(() => parse(bad), throwsA(isA<ShareLinkFailure>()), reason: bad);
    }
  });

  test('diagnóstico de compartir registra tipos permitidos sin valores', () {
    final entry = H4ContractDiagnostics.describe(
      'POST',
      '/apix/facturas/id-privado/compartir',
      201,
      {
        'ok': true,
        'url': 'https://factura.ia3x.com/archivos/token-privado',
        'expira': '2026-12-07T12:00:00Z',
        'dato_privado': 'NO_REGISTRAR',
      },
    );
    expect(entry, contains('etapa=http_recibido'));
    expect(entry, contains('url=string'));
    expect(entry, contains('expira=string'));
    expect(entry, isNot(contains('token-privado')));
    expect(entry, isNot(contains('dato_privado')));
    expect(entry, isNot(contains('id-privado')));
  });

  test('diagnóstico detecta alias de enlace y expiración sin leer valores', () {
    final entry = H4ContractDiagnostics.describe(
      'POST',
      '/apix/facturas/id-privado/compartir',
      201,
      {'ok': true, 'enlace': 'valor-privado', 'expiracion': 'fecha-privada'},
    );
    expect(entry, contains('enlace=string'));
    expect(entry, contains('expiracion=string'));
    expect(entry, isNot(contains('valor-privado')));
    expect(entry, isNot(contains('fecha-privada')));
  });

  test('diagnóstico de estado usa ruta ASCII parametrizada', () {
    final entry = H4ContractDiagnostics.describe(
      'GET',
      '/apix/facturas/id-privado/estado',
      200,
      {'ok': true, 'estado_dgii': 'rechazado'},
    );
    expect(entry, contains('/facturas/{id}/estado'));
    expect(entry, isNot(contains('id-privado')));
    expect(entry, isNot(contains('acción')));
  });

  test('diagnóstico de cálculo no se clasifica como detalle H4', () {
    final entry = H4ContractDiagnostics.describe(
      'POST',
      '/apix/facturas/calcular',
      200,
      {'ok': true},
    );
    expect(entry, contains('/facturas/calcular'));
    expect(entry, isNot(contains('/facturas/{id}')));
  });
}

Map<String, dynamic> record() => {
  'id': 'f1',
  'uid': 'uid-sintetico',
  'tipo_ecf': '32',
  'ncf': 'NCF_SINTETICO',
  'fecha_emision': '2026-12-06',
  'receptor': {'razon_social': 'Receptor sintético'},
  'total': 590,
  'estado_dgii': 'rechazado',
  'mensaje_dgii': 'Motivo sintético',
  'ubicacion': {'latitud': 18.5, 'longitud': -69.9},
  'items': [
    {
      'descripcion': 'Artículo',
      'cantidad': 2,
      'precio_unitario': 250,
      'descuento': 0,
      'itbis': 90,
      'subtotal': 500,
    },
  ],
};

class FakeHistoryApi extends ChangeNotifier
    implements PrivateApi, PrivateBinaryApi {
  final answers = <Map<String, dynamic>>[];
  final paths = <String>[];
  final methods = <String>[];
  final queries = <Map<String, dynamic>?>[];
  Uint8List bytes = Uint8List(0);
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
    methods.add(method);
    paths.add(path);
    queries.add(query);
    return answers.removeAt(0);
  }

  @override
  Future<Uint8List> requestPrivateBytes(String path) async {
    paths.add(path);
    return bytes;
  }
}

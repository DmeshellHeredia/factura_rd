import 'package:factura_rd/core/api/h3_contract_diagnostics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('diagnóstico H3 conserva forma pero oculta valores privados', () {
    final line = H3ContractDiagnostics.describe(
      method: 'POST',
      path: '/apix/facturas',
      status: 201,
      request: {
        'tipo_ecf': '31',
        'cliente_id': 'cliente-privado',
        'latitud': 18.54321,
        'longitud': -69.98765,
        'items': [
          {
            'producto_id': 'producto-privado',
            'cantidad': 2,
            'precio_unitario': 123.45,
          },
        ],
        'uid': 'uid-privado',
      },
      body: {
        'ok': true,
        'factura': {
          'id': 'factura-privada',
          'ncf': 'NCF-PRIVADO',
          'track_id': 'track-privado',
          'total': 123.45,
          'estado_dgii': 'enviado',
        },
      },
    )!;
    expect(line, contains('POST /facturas HTTP 201'));
    expect(line, contains('latitud=numero'));
    expect(line, contains('cantidad_items=1'));
    expect(line, contains('estado_documentado=true'));
    for (final secret in [
      'cliente-privado',
      'producto-privado',
      'factura-privada',
      'NCF-PRIVADO',
      'track-privado',
      '18.54321',
      '-69.98765',
      '123.45',
      'uid-privado',
    ]) {
      expect(line, isNot(contains(secret)));
    }
  });

  test(
    'diagnóstico de lista y cálculo indica tipos y faltantes sin valores',
    () {
      final listing = H3ContractDiagnostics.describe(
        method: 'GET',
        path: '/apix/facturas',
        status: 200,
        request: null,
        body: {
          'ok': true,
          'total': 1,
          'pagina': 1,
          'facturas': [
            {'id': 'privado', 'uid': 'uid-privado', 'tipo_ecf': '32'},
          ],
        },
      )!;
      expect(listing, contains('facturas.item.uid=string'));
      expect(listing, contains('facturas.item.tipo_ecf=string'));
      expect(listing, isNot(contains('uid-privado')));
      final calc = H3ContractDiagnostics.describe(
        method: 'POST',
        path: '/apix/facturas/calcular',
        status: 200,
        request: {'tipo_ecf': '32', 'items': []},
        body: {
          'ok': true,
          'calculo': {
            'tipo_ecf': '32',
            'envio_dgii': 'RFCE',
            'items': [
              {'descripcion': 'privada', 'cantidad': 1, 'total': 100},
            ],
          },
        },
      )!;
      expect(calc, contains('calculo.items.cantidad=1'));
      expect(calc, contains('calculo.envio_dgii=string'));
      expect(calc, isNot(contains('envio_dgii_documentado=false')));
      expect(calc, isNot(contains('privada')));
      expect(calc, isNot(contains('100')));
    },
  );
}

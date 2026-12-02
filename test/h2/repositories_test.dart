import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/catalogs/catalog_repository.dart';
import 'package:factura_rd/features/clients/client_repository.dart';
import 'package:factura_rd/features/products/product_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'clientes: lista paginada conserva RNC e invoca q/pagina/por_pagina',
    () async {
      final api = FakePrivateApi()
        ..expected.add('GET /apix/clientes')
        ..answers.add({
          'ok': true,
          'total': 21,
          'pagina': 2,
          'por_pagina': 20,
          'clientes': [
            {'id': 'c-1', 'nombre': 'Empresa de prueba', 'rnc': '000000001'},
          ],
        });
      final result = await ClientRepository(api)
          .list(query: 'Empresa', page: 2);
      expect(result.total, 21);
      expect(result.items.single.rnc, '000000001');
      expect(api.calls.single.method, 'GET');
      expect(api.calls.single.path, '/apix/clientes');
      expect(api.calls.single.query, {
        'q': 'Empresa',
        'pagina': 2,
        'por_pagina': 20,
      });
    },
  );

  test(
    'clientes: crear, detalle, PUT completo y DELETE mantienen IDs string',
    () async {
      final api = FakePrivateApi()
        ..expected.addAll([
          'POST /apix/clientes',
          'GET /apix/clientes/c-01',
          'PUT /apix/clientes/c-01',
          'DELETE /apix/clientes/c-01',
        ])
        ..answers.addAll([
          {
            'ok': true,
            'cliente': {'id': 'c-01', 'nombre': 'Prueba', 'rnc': '000000001'},
          },
          {
            'ok': true,
            'cliente': {'id': 'c-01', 'nombre': 'Prueba', 'rnc': '000000001'},
          },
          {'ok': true},
          {'ok': true},
        ]);
      final repository = ClientRepository(api);
      final draft = ClientDraft(
        name: 'Prueba',
        rnc: '000000001',
        phone: '809-555-0000',
      );
      expect((await repository.create(draft)).id, 'c-01');
      expect((await repository.get('c-01')).id, 'c-01');
      await repository.update('c-01', draft);
      await repository.delete('c-01');
      expect(api.calls.map((call) => '${call.method} ${call.path}'), [
        'POST /apix/clientes',
        'GET /apix/clientes/c-01',
        'PUT /apix/clientes/c-01',
        'DELETE /apix/clientes/c-01',
      ]);
      expect(api.calls[0].data?['rnc'], '000000001');
      expect(api.calls[2].data?['nombre'], 'Prueba');
      expect(api.calls[2].data?['rnc'], '000000001');
      expect(api.calls[2].data?['telefono'], '809-555-0000');
    },
  );

  test(
    'productos: precio decimal y catálogos via payload documentado',
    () async {
      final api = FakePrivateApi()
        ..expected.addAll([
          'GET /apix/productos',
          'POST /apix/productos',
          'GET /apix/productos/p-1',
          'PUT /apix/productos/p-1',
          'DELETE /apix/productos/p-1',
        ])
        ..answers.addAll([
          {
            'ok': true,
            'total': 1,
            'pagina': 1,
            'por_pagina': 20,
            'categorias': ['Prueba'],
            'productos': [
              {
                'id': 'p-1',
                'nombre': 'Artículo',
                'precio': 12.75,
                'tasa_itbis': 18,
                'unidad_medida': 47,
                'bien_servicio': 1,
                'activo': true,
                'codigo': null,
              },
            ],
          },
          {
            'ok': true,
            'producto': {'id': 'p-1', 'nombre': 'Artículo', 'precio': 12.75},
          },
          {
            'ok': true,
            'producto': {'id': 'p-1', 'nombre': 'Artículo', 'precio': 12.75},
          },
          {'ok': true},
          {'ok': true},
        ]);
      final repository = ProductRepository(api);
      final page = await repository.list(query: 'Art', page: 1);
      expect(page.items.single.price, 12.75);
      expect(page.items.single.code, isNull);
      expect(api.calls.first.query, {
        'q': 'Art',
        'pagina': 1,
        'por_pagina': 20,
      });
      final draft = ProductDraft(
        name: 'Artículo',
        price: 12.75,
        taxRate: 18,
        unitCode: 47,
        goodsServiceCode: 1,
        active: true,
      );
      expect((await repository.create(draft)).id, 'p-1');
      expect((await repository.get('p-1')).price, 12.75);
      await repository.update('p-1', draft);
      await repository.delete('p-1');
      expect(api.calls[1].data?['precio'], 12.75);
      expect(api.calls[1].data?['tasa_itbis'], 18);
      expect(api.calls[1].data?['unidad_medida'], 47);
      expect(api.calls[1].data?['bien_servicio'], 1);
      expect(api.calls[3].method, 'PUT');
    },
  );

  test('catálogos y RNC: tipos, nullable y ceros iniciales', () async {
    final api = FakePrivateApi()
      ..expected.addAll([
        'GET /apix/catalogos/unidades_medida',
        'GET /apix/rnc/000000001',
      ])
      ..answers.addAll([
        {
          'ok': true,
          'catalogo': 'unidades_medida',
          'total': 1,
          'items': [
            {'codigo': '47', 'nombre': 'Unidad'},
          ],
        },
        {
          'ok': true,
          'contribuyente': {
            'rnc': '000000001',
            'nombre': 'Entidad de prueba',
            'nombre_comercial': 'Prueba',
            'facturador_electronico': null,
          },
        },
      ]);
    final options = await CatalogRepository(api).get('unidades_medida');
    expect(options.single.code, '47');
    final taxpayer = await ClientRepository(api).lookupRnc('000000001');
    expect(taxpayer.rnc, '000000001');
    expect(taxpayer.electronicInvoicer, isNull);
    expect(api.calls.last.path, '/apix/rnc/000000001');
  });

  test(
    'catálogos reales normalizan enteros y conservan códigos geográficos',
    () async {
      final provinces = List.generate(
        32,
        (index) => {
          'codigo': index < 9
              ? '${(index + 1).toString().padLeft(2, '0')}0000'
              : (index + 1) * 10000,
          'nombre': 'Provincia ${index + 1}',
        },
      );
      final units = List.generate(
        48,
        (index) => {
          'codigo': index + 1,
          'nombre': index == 46 ? 'Unidad' : 'Unidad ${index + 1}',
        },
      );
      final api = FakePrivateApi()
        ..expected.addAll([
          'GET /apix/catalogos/provincias',
          'GET /apix/catalogos/municipios',
          'GET /apix/catalogos/tasas_itbis',
          'GET /apix/catalogos/unidades_medida',
          'GET /apix/catalogos/bien_servicio',
        ])
        ..answers.addAll([
          {
            'ok': true,
            'catalogo': 'provincias',
            'total': 32,
            'items': provinces,
          },
          {
            'ok': true,
            'catalogo': 'municipios',
            'total': 1,
            'items': [
              {
                'codigo': '010100',
                'nombre': 'Santo Domingo de Guzmán',
                'provincia': '010000',
              },
            ],
          },
          {
            'ok': true,
            'catalogo': 'tasas_itbis',
            'total': 3,
            'items': [
              {'codigo': 18, 'nombre': 'ITBIS 18%'},
              {'codigo': 16, 'nombre': 'ITBIS 16%'},
              {'codigo': 0, 'nombre': 'Exento'},
            ],
          },
          {
            'ok': true,
            'catalogo': 'unidades_medida',
            'total': 48,
            'items': units,
          },
          {
            'ok': true,
            'catalogo': 'bien_servicio',
            'total': 2,
            'items': [
              {'codigo': 1, 'nombre': 'Bien'},
              {'codigo': 2, 'nombre': 'Servicio'},
            ],
          },
        ]);
      final repo = CatalogRepository(api);
      final parsedProvinces = await repo.get('provincias');
      expect(parsedProvinces, hasLength(32));
      expect(parsedProvinces.first.code, '010000');
      expect(parsedProvinces[9].code, '100000');
      expect(parsedProvinces.last.code, '320000');
      expect(
        (await repo.get('municipios', province: '010000')).single.code,
        '010100',
      );
      expect(api.calls[1].query, {'provincia': '010000'});
      expect((await repo.get('tasas_itbis')).map((e) => e.code), [
        '18',
        '16',
        '0',
      ]);
      final parsedUnits = await repo.get('unidades_medida');
      expect(parsedUnits, hasLength(48));
      expect(parsedUnits[46].code, '47');
      expect((await repo.get('bien_servicio')).map((e) => e.code), ['1', '2']);
    },
  );

  test(
    'catálogos rechazan códigos y nombres inválidos sin cachearlos',
    () async {
      final bad = <Object?>[
        null,
        true,
        {},
        [],
        18.5,
        18.0,
        17,
        -1,
        '1.5',
        '',
        'x',
      ];
      final api = FakePrivateApi();
      for (final value in bad) {
        api.expected.add('GET /apix/catalogos/tasas_itbis');
        api.answers.add({
          'ok': true,
          'catalogo': 'tasas_itbis',
          'total': 1,
          'items': [
            {'codigo': value, 'nombre': 'Tasa'},
          ],
        });
      }
      api.expected.addAll(List.filled(5, 'GET /apix/catalogos/provincias'));
      api.answers.addAll([
        {
          'ok': true,
          'catalogo': 'provincias',
          'total': 1,
          'items': [
            {'codigo': 10000, 'nombre': 'Provincia'},
          ],
        },
        {
          'ok': true,
          'catalogo': 'provincias',
          'total': 1,
          'items': [
            {'codigo': '01000', 'nombre': 'Provincia'},
          ],
        },
        {
          'ok': true,
          'catalogo': 'provincias',
          'total': 1,
          'items': [
            {'codigo': '010000', 'nombre': '  '},
          ],
        },
        {
          'ok': true,
          'catalogo': 'provincias',
          'total': 1,
          'items': [
            {'codigo': '000000', 'nombre': 'Provincia'},
          ],
        },
        {
          'ok': true,
          'catalogo': 'provincias',
          'total': 2,
          'items': [
            {'codigo': '010000', 'nombre': 'Primera'},
            {'codigo': '010000', 'nombre': 'Duplicada'},
          ],
        },
      ]);
      final repo = CatalogRepository(api);
      for (var i = 0; i < bad.length; i++) {
        await expectLater(repo.get('tasas_itbis'), throwsA(isA<ApiFailure>()));
      }
      for (var i = 0; i < 5; i++) {
        await expectLater(repo.get('provincias'), throwsA(isA<ApiFailure>()));
      }
      expect(api.expected, isEmpty);
    },
  );

  test('RNC 404/429 y respuesta incompleta se distinguen', () async {
    final api = FakePrivateApi()
      ..expected.addAll(List.filled(3, 'GET /apix/rnc/000000001'))
      ..answers.addAll([
        const ApiFailure(ApiFailureKind.notFound),
        const ApiFailure(
          ApiFailureKind.rateLimited,
          retryAfter: Duration(seconds: 9),
        ),
        {
          'ok': true,
          'contribuyente': {'rnc': '000000001'},
        },
      ]);
    final repository = ClientRepository(api);
    await expectLater(
      repository.lookupRnc('000000001'),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.notFound,
        ),
      ),
    );
    await expectLater(
      repository.lookupRnc('000000001'),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.rateLimited,
        ),
      ),
    );
    await expectLater(
      repository.lookupRnc('000000001'),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.invalidResponse,
        ),
      ),
    );
  });

  test('listas y catálogos mal formados no se convierten en vacíos', () async {
    final api = FakePrivateApi()
      ..expected.addAll([
        'GET /apix/clientes',
        'GET /apix/catalogos/tasas_itbis',
      ])
      ..answers.addAll([
        {'ok': true, 'clientes': []},
        {'ok': true, 'catalogo': 'tasas_itbis', 'items': 'invalido'},
      ]);
    await expectLater(
      ClientRepository(api).list(),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.invalidResponse,
        ),
      ),
    );
    await expectLater(
      CatalogRepository(api).get('tasas_itbis'),
      throwsA(
        isA<ApiFailure>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.invalidResponse,
        ),
      ),
    );
  });

  test('cliente: coordenadas del detalle y limpieza explícita de opcionales en PUT', () async {
    final api = FakePrivateApi()
      ..expected.addAll(['GET /apix/clientes/c1', 'PUT /apix/clientes/c1'])
      ..answers.addAll([
        {
          'ok': true,
          'cliente': {
            'id': 'c1',
            'nombre': 'Ejemplo',
            'rnc': '000000001',
            'latitud': 18.4861,
            'longitud': -69.9312,
          },
        },
        {'ok': true},
      ]);
    final repo = ClientRepository(api);
    final client = await repo.get('c1');
    expect(client.latitude, 18.4861);
    expect(client.longitude, -69.9312);
    await repo.update(
      'c1',
      const ClientDraft(
        name: 'Ejemplo',
        rnc: '',
        tradeName: '',
        phone: '',
        email: '',
        address: '',
        province: '',
        municipality: '',
        clearLatitude: true,
        clearLongitude: true,
      ),
    );
    expect(api.calls.last.data, containsPair('rnc', ''));
    expect(api.calls.last.data, containsPair('nombre_comercial', ''));
    expect(api.calls.last.data, containsPair('telefono', ''));
    expect(api.calls.last.data, containsPair('correo', ''));
    expect(api.calls.last.data, containsPair('direccion', ''));
    expect(api.calls.last.data, containsPair('provincia', ''));
    expect(api.calls.last.data, containsPair('municipio', ''));
    expect(api.calls.last.data, containsPair('latitud', null));
    expect(api.calls.last.data, containsPair('longitud', null));
    expect(
      const ClientDraft(
        name: 'Ejemplo',
        province: '010000',
        municipality: '010100',
      ).toJson(),
      containsPair('provincia', '010000'),
    );
    expect(
      const ClientDraft(
        name: 'Ejemplo',
        province: '010000',
        municipality: '010100',
      ).toJson(),
      containsPair('municipio', '010100'),
    );
  });

  test('producto: código omitido en POST y vaciado explícito en PUT', () async {
    final api = FakePrivateApi()
      ..expected.addAll(['POST /apix/productos', 'PUT /apix/productos/p1'])
      ..answers.addAll([
        {
          'ok': true,
          'producto': {'id': 'p1', 'nombre': 'Ejemplo', 'precio': 12.75},
        },
        {'ok': true},
      ]);
    final repo = ProductRepository(api);
    await repo.create(
      const ProductDraft(
        name: 'Ejemplo',
        price: 12.75,
        taxRate: 18,
        unitCode: 47,
        goodsServiceCode: 1,
        active: true,
      ),
    );
    expect(api.calls.first.data!.containsKey('codigo'), isFalse);
    await repo.update(
      'p1',
      const ProductDraft(
        name: 'Ejemplo',
        price: 12.75,
        taxRate: 18,
        unitCode: 47,
        goodsServiceCode: 1,
        active: true,
        code: '',
        category: '',
        description: '',
      ),
    );
    expect(api.calls.last.data, containsPair('codigo', ''));
    expect(api.calls.last.data, containsPair('categoria', ''));
    expect(api.calls.last.data, containsPair('descripcion', ''));
  });

  test(
    'respuesta inválida tras 2xx de mutación deja resultado incierto',
    () async {
      final api = FakePrivateApi()
        ..expected.addAll([
          'POST /apix/clientes',
          'POST /apix/productos',
          'DELETE /apix/clientes/c1',
        ])
        ..answers.addAll([
          {
            'ok': true,
            'cliente': {'id': 7},
          },
          {'ok': true, 'producto': 'invalido'},
          const ApiFailure(ApiFailureKind.invalidResponse),
        ]);
      await expectLater(
        ClientRepository(api).create(const ClientDraft(name: 'Ejemplo')),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.kind,
            'kind',
            ApiFailureKind.uncertain,
          ),
        ),
      );
      await expectLater(
        ProductRepository(api).create(
          const ProductDraft(
            name: 'Ejemplo',
            price: 1.25,
            taxRate: 18,
            unitCode: 47,
            goodsServiceCode: 1,
            active: true,
          ),
        ),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.kind,
            'kind',
            ApiFailureKind.uncertain,
          ),
        ),
      );
      await expectLater(
        ClientRepository(api).delete('c1'),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.kind,
            'kind',
            ApiFailureKind.uncertain,
          ),
        ),
      );
    },
  );
}

class ApiCall {
  ApiCall(this.method, this.path, this.query, this.data);
  final String method;
  final String path;
  final Map<String, dynamic>? query;
  final Map<String, dynamic>? data;
}

class FakePrivateApi extends ChangeNotifier implements PrivateApi {
  final answers = <Object>[];
  final calls = <ApiCall>[];
  final expected = <String>[];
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
    if (expected.isEmpty || expected.removeAt(0) != '$method $path') {
      throw StateError('Método o ruta H2 inesperados');
    }
    calls.add(ApiCall(method, path, query, data));
    final result = answers.removeAt(0);
    if (result is ApiFailure) throw result;
    return result as Map<String, dynamic>;
  }
}

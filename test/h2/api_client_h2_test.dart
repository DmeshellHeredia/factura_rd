import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:factura_rd/core/api/api_client.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/h2_contract_diagnostics.dart';
import 'package:factura_rd/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    '2xx mal formado es incierto para POST y respuesta inválida para GET',
    () async {
      final adapter = H2Adapter()
        ..reply(201, {'ok': false})
        ..reply(200, {'ok': false});
      final api = ApiClient(
        dio: Dio()..httpClientAdapter = adapter,
        configuration: const AppConfig(matricula: 'TEST'),
      );
      await expectLater(
        api.requestWithToken(
          method: 'POST',
          path: '/apix/clientes',
          token: 'TOKEN_FICTICIO',
          data: {'nombre': 'Prueba'},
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
        api.requestWithToken(
          method: 'GET',
          path: '/apix/clientes',
          token: 'TOKEN_FICTICIO',
        ),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.kind,
            'kind',
            ApiFailureKind.invalidResponse,
          ),
        ),
      );
    },
  );

  test(
    '429 usa header válido, cuerpo válido y respaldo de 60 segundos',
    () async {
      final adapter = H2Adapter()
        ..reply(
          429,
          {'ok': false, 'reintentar_en': 7},
          headers: {
            'retry-after': ['12'],
          },
        )
        ..reply(
          429,
          {'ok': false, 'reintentar_en': 7},
          headers: {
            'retry-after': ['0'],
          },
        )
        ..reply(
          429,
          {'ok': false, 'reintentar_en': 0},
          headers: {
            'retry-after': ['-1'],
          },
        );
      final api = ApiClient(
        dio: Dio()..httpClientAdapter = adapter,
        configuration: const AppConfig(matricula: 'TEST'),
      );
      for (final expected in [12, 7, 60]) {
        try {
          await api.requestWithToken(
            method: 'GET',
            path: '/apix/clientes',
            token: 'TOKEN_FICTICIO',
          );
          fail('Se esperaba 429');
        } on ApiFailure catch (e) {
          expect(e.kind, ApiFailureKind.rateLimited);
          expect(e.retryAfter, Duration(seconds: expected));
        }
      }
    },
  );

  test('diagnóstico H2 parametriza rutas y no imprime valores privados', () {
    final detail = H2ContractDiagnostics.describe(
      method: 'GET',
      path: '/apix/clientes/id-PRIVADO',
      status: 200,
      body: {
        'ok': true,
        'cliente': {
          'id': 'id-PRIVADO',
          'nombre': 'NOMBRE_PRIVADO',
          'rnc': '000000001',
          'latitud': 18.4,
        },
      },
    )!;
    expect(detail, contains('/clientes/{id}'));
    expect(detail, contains('cliente.nombre=string'));
    for (final secret in [
      'id-PRIVADO',
      'NOMBRE_PRIVADO',
      '000000001',
      '18.4',
    ]) {
      expect(detail, isNot(contains(secret)));
    }
    final rnc = H2ContractDiagnostics.describe(
      method: 'GET',
      path: '/apix/rnc/000000001',
      status: 200,
      body: {
        'ok': true,
        'contribuyente': {'rnc': '000000001', 'nombre': 'NOMBRE_PRIVADO'},
      },
    )!;
    expect(rnc, contains('/rnc/{rnc}'));
    expect(rnc, isNot(contains('000000001')));
    final catalog = H2ContractDiagnostics.describe(
      method: 'GET',
      path: '/apix/catalogos/unidades_medida',
      status: 200,
      body: {
        'ok': true,
        'catalogo': 'unidades_medida',
        'total': 2,
        'items': [
          {'codigo': '47', 'nombre': 'Unidad'},
          {'codigo': 'PRIVADO!', 'nombre': 'NOMBRE_PRIVADO'},
        ],
      },
    )!;
    expect(catalog, contains('codigos=47'));
    expect(catalog, isNot(contains('PRIVADO!')));
    expect(catalog, isNot(contains('NOMBRE_PRIVADO')));
  });

  test('diagnóstico de catálogo explica la incompatibilidad estructural', () {
    final entry = H2ContractDiagnostics.describe(
      method: 'GET',
      path: '/apix/catalogos/provincias',
      status: 200,
      body: {
        'ok': true,
        'catalogo': 'provincias',
        'total': 1,
        'items': [
          {'codigo': '010000', 'descripcion': 'Provincia pública'},
        ],
      },
    )!;
    expect(entry, contains('campos=codigo:string,descripcion:string'));
    expect(entry, contains('rechazo=items[0].nombre:ausente'));
    expect(entry, contains('codigos=010000'));
    expect(entry, isNot(contains('Provincia pública')));
  });

  test('diagnóstico comparte reglas del parser para códigos mixtos', () {
    final valid = H2ContractDiagnostics.describe(
      method: 'GET',
      path: '/apix/catalogos/provincias',
      status: 200,
      body: {
        'ok': true,
        'catalogo': 'provincias',
        'total': 2,
        'items': [
          {'codigo': '010000', 'nombre': 'Distrito Nacional'},
          {'codigo': 100000, 'nombre': 'Independencia'},
        ],
      },
    )!;
    expect(valid, contains('rechazo=ninguno'));
    expect(valid, contains('codigos=010000,100000'));
    final invalid = H2ContractDiagnostics.describe(
      method: 'GET',
      path: '/apix/catalogos/provincias',
      status: 200,
      body: {
        'ok': true,
        'catalogo': 'provincias',
        'total': 1,
        'items': [
          {'codigo': true, 'nombre': 'Inválida'},
        ],
      },
    )!;
    expect(invalid, contains('rechazo=items[0].codigo:bool'));
  });

  test(
    'ApiClient emite valores públicos de catálogo sin filtrar privados',
    () async {
      final adapter = H2Adapter()
        ..reply(200, {
          'ok': true,
          'catalogo': 'tasas_itbis',
          'total': 2,
          'items': [
            {'codigo': 18, 'nombre': 'ITBIS 18%'},
            {
              'codigo': 0,
              'nombre': 'Exento',
              'rnc': '000000001',
              'token': 'TOKEN_PRIVADO',
              'correo': 'privado@example.test',
            },
          ],
        });
      final lines = <String>[];
      final api = ApiClient(
        dio: Dio()..httpClientAdapter = adapter,
        configuration: const AppConfig(matricula: 'TEST'),
        diagnostics: lines.add,
      );
      await api.requestWithToken(
        method: 'GET',
        path: '/apix/catalogos/tasas_itbis',
        token: 'TOKEN_FICTICIO',
      );
      expect(lines.any((e) => e.contains('rechazo=ninguno')), isTrue);
      expect(
        lines.any(
          (e) =>
              e.contains('item=0') &&
              e.contains('codigo:18') &&
              e.contains('nombre:ITBIS 18%'),
        ),
        isTrue,
      );
      final output = lines.join('\n');
      for (final secret in [
        '000000001',
        'TOKEN_PRIVADO',
        'privado@example.test',
        'TOKEN_FICTICIO',
      ]) {
        expect(output, isNot(contains(secret)));
      }
    },
  );
}

class H2Adapter implements HttpClientAdapter {
  final responses = <ResponseBody>[];
  void reply(int status, Object data, {Map<String, List<String>>? headers}) =>
      responses.add(
        ResponseBody.fromString(
          jsonEncode(data),
          status,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
            ...?headers,
          },
        ),
      );
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => responses.removeAt(0);
  @override
  void close({bool force = false}) {}
}

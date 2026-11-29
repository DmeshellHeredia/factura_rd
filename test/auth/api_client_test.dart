import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:factura_rd/core/api/api_client.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/config/app_config.dart';

void main() {
  late RecordingAdapter adapter;
  late ApiClient api;

  setUp(() {
    adapter = RecordingAdapter();
    final dio = Dio();
    dio.httpClientAdapter = adapter;
    api = ApiClient(
      dio: dio,
      configuration: const AppConfig(matricula: 'M-TEST'),
    );
  });

  test('registra con prefijo apix y matrícula, sin Bearer', () async {
    adapter.enqueueJson(201, {'ok': true, 'mensaje': 'creado', 'usuario': {}});

    await api.register(
      email: 'persona@example.test',
      firstName: 'Ada',
      lastName: 'Lovelace',
      password: 'secreto1',
    );

    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.uri.toString(), 'https://factura.ia3x.com/apix/usuarios');
    expect(request.headers['authorization'], 'M-TEST');
    expect(request.headers['authorization'], isNot(startsWith('Bearer ')));
    expect(request.data, containsPair('correo', 'persona@example.test'));
  });

  test('login acepta solo el token exacto para la siguiente sesión', () async {
    adapter.enqueueJson(200, _loginResponse());

    final session = await api.login(
      email: 'persona@example.test',
      password: 'secreto1',
    );

    expect(session.token, 'token-de-prueba');
    expect(adapter.requests.single.headers['authorization'], 'M-TEST');
    adapter.enqueueJson(200, {
      'ok': true,
      'usuario': {'correo': 'persona@example.test'},
    });
    await api.currentUser(session.token);
    expect(adapter.requests.last.headers['authorization'], 'token-de-prueba');
  });

  test(
    'cubre reset, me, cambio y logout con token sin esquema Bearer',
    () async {
      adapter.enqueueJson(200, {
        'ok': true,
        'clave_temporal': 'temporal-no-persistida',
      });
      await api.resetPassword(email: 'persona@example.test');
      adapter.enqueueJson(200, {
        'ok': true,
        'usuario': {'correo': 'persona@example.test'},
      });
      await api.currentUser('token-de-prueba');
      adapter.enqueueJson(200, {'ok': true, 'mensaje': 'actualizada'});
      await api.changePassword(
        token: 'token-de-prueba',
        newPassword: 'nueva123',
      );
      adapter.enqueueJson(200, {'ok': true, 'cerrado': true});
      await api.logout('token-de-prueba');

      expect(adapter.requests.map((item) => item.uri.path), [
        '/apix/auth/reset',
        '/apix/auth/me',
        '/apix/auth/cambiar-clave',
        '/apix/auth/logout',
      ]);
      expect(adapter.requests[0].headers['authorization'], 'M-TEST');
      for (final request in adapter.requests.skip(1)) {
        expect(request.headers['authorization'], 'token-de-prueba');
        expect(request.headers['authorization'], isNot(startsWith('Bearer ')));
      }
    },
  );

  test(
    'clasifica códigos HTTP y nunca reintenta 429 automáticamente',
    () async {
      final cases = <int, ApiFailureKind>{
        401: ApiFailureKind.unauthorized,
        404: ApiFailureKind.notFound,
        409: ApiFailureKind.conflict,
        422: ApiFailureKind.validation,
        500: ApiFailureKind.server,
      };
      for (final entry in cases.entries) {
        adapter.enqueueJson(entry.key, {'ok': false, 'error': 'falló'});
        await expectLater(
          api.currentUser('token-de-prueba'),
          throwsA(
            isA<ApiFailure>().having(
              (error) => error.kind,
              'kind',
              entry.value,
            ),
          ),
        );
      }
      adapter.enqueueJson(
        429,
        {'ok': false, 'reintentar_en': 12},
        headers: {
          'retry-after': ['12'],
        },
      );
      await expectLater(
        api.currentUser('token-de-prueba'),
        throwsA(
          isA<ApiFailure>().having(
            (error) => error.kind,
            'kind',
            ApiFailureKind.rateLimited,
          ),
        ),
      );
      expect(adapter.requests, hasLength(6));
    },
  );

  test(
    'rechaza respuesta no JSON y timeout sin filtrar datos sensibles',
    () async {
      adapter.enqueueText(200, '<html>error</html>');
      await expectLater(
        api.currentUser('token-de-prueba'),
        throwsA(
          isA<ApiFailure>().having(
            (error) => error.kind,
            'kind',
            ApiFailureKind.invalidResponse,
          ),
        ),
      );
      adapter.enqueueError(DioExceptionType.connectionTimeout);
      await expectLater(
        api.currentUser('token-de-prueba'),
        throwsA(
          isA<ApiFailure>().having(
            (error) => error.kind,
            'kind',
            ApiFailureKind.timeout,
          ),
        ),
      );
    },
  );

  test('rechaza rutas fuera del host y prefijo oficial antes de enviar credenciales', () async {
    await expectLater(
      api.request(method: 'GET', path: 'https://example.test/steal'),
      throwsA(
        isA<ApiFailure>().having(
          (error) => error.kind,
          'kind',
          ApiFailureKind.invalidRequest,
        ),
      ),
    );
    expect(adapter.requests, isEmpty);
  });

  test(
    'H1.1: diagnóstico de autenticación sólo emite forma conocida',
    () async {
      final entries = <String>[];
      final dio = Dio()..httpClientAdapter = adapter;
      final diagnosticApi = ApiClient(
        dio: dio,
        configuration: const AppConfig(matricula: 'MATRICULA-PRIVADA'),
        diagnostics: entries.add,
      );
      adapter.enqueueJson(200, {
        'ok': true,
        'mensaje': 'mensaje privado',
        'token': 'TOKEN-PRIVADO',
        'expira': '2030-01-01T00:00:00Z',
        'debe_cambiar_clave': false,
        'usuario': {
          'id': 42,
          'correo': 'privado@example.test',
          'nombre': 'Nombre privado',
          'campo_desconocido': 'otro secreto',
        },
      });
      await diagnosticApi.login(
        email: 'privado@example.test',
        password: 'CLAVE-PRIVADA',
      );
      expect(entries, hasLength(1));
      expect(entries.single, contains('POST /auth/login HTTP 200'));
      expect(entries.single, contains('token=string'));
      expect(entries.single, contains('usuario.correo=string'));
      expect(entries.single, contains('usuario.apellido=ausente'));
      expect(entries.single, contains('valida=true'));
      for (final secret in [
        'MATRICULA-PRIVADA',
        'TOKEN-PRIVADO',
        'CLAVE-PRIVADA',
        'privado@example.test',
        'Nombre privado',
        'mensaje privado',
        'campo_desconocido',
        'otro secreto',
      ]) {
        expect(entries.single, isNot(contains(secret)));
      }
      adapter.enqueueJson(401, {
        'ok': false,
        'error': 'error privado',
        'codigo': 'CODIGO_PRIVADO',
      });
      await expectLater(
        diagnosticApi.currentUser('TOKEN-PRIVADO'),
        throwsA(isA<ApiFailure>()),
      );
      expect(entries.last, contains('GET /auth/me HTTP 401'));
      expect(entries.last, contains('valida=false'));
      expect(entries.last, isNot(contains('error privado')));
      expect(entries.last, isNot(contains('CODIGO_PRIVADO')));
    },
  );
}

Map<String, Object> _loginResponse() => {
  'ok': true,
  'token': 'token-de-prueba',
  'expira': '2030-01-01T12:00:00.000Z',
  'debe_cambiar_clave': false,
  'usuario': {'correo': 'persona@example.test'},
};

class RecordingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  final List<_AdapterResponse> _responses = [];

  void enqueueJson(
    int status,
    Object body, {
    Map<String, List<String>>? headers,
  }) {
    _responses.add(_AdapterResponse.json(status, body, headers: headers));
  }

  void enqueueText(int status, String body) =>
      _responses.add(_AdapterResponse.text(status, body));

  void enqueueError(DioExceptionType type) =>
      _responses.add(_AdapterResponse.error(type));

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final response = _responses.removeAt(0);
    if (response.errorType != null) {
      throw DioException(requestOptions: options, type: response.errorType!);
    }
    return ResponseBody.fromString(
      response.body!,
      response.status!,
      headers: response.headers,
    );
  }
}

class _AdapterResponse {
  _AdapterResponse.json(
    this.status,
    Object body, {
    Map<String, List<String>>? headers,
  }) : body = jsonEncode(body),
       headers = {
         Headers.contentTypeHeader: [Headers.jsonContentType],
         ...?headers,
       },
       errorType = null;

  _AdapterResponse.text(this.status, this.body)
    : headers = {
        Headers.contentTypeHeader: [Headers.textPlainContentType],
      },
      errorType = null;

  _AdapterResponse.error(this.errorType)
    : status = null,
      body = null,
      headers = const {};

  final int? status;
  final String? body;
  final Map<String, List<String>> headers;
  final DioExceptionType? errorType;
}

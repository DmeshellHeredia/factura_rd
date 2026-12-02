import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:factura_rd/core/api/api_client.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/config/app_config.dart';
import 'package:factura_rd/features/auth/session_controller.dart';
import 'package:factura_rd/features/auth/session_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'A1: 401 autenticado atraviesa Dio y cierra sesión, login 401 no la cierra',
    () async {
      final adapter = QueueAdapter();
      final dio = Dio()..httpClientAdapter = adapter;
      final api = ApiClient(
        dio: dio,
        configuration: const AppConfig(matricula: 'TEST'),
      );
      final store = ProbeStore();
      final controller = SessionController(gateway: api, store: store);
      adapter.reply(200, loginBody());
      await controller.login(email: 'a@b.co', password: 'abcdef');
      expect(controller.status, SessionStatus.authenticated);
      adapter.reply(401, {'ok': false, 'error': 'incorrecto'});
      await expectLater(
        api.login(email: 'a@b.co', password: 'wrong'),
        throwsA(isA<ApiFailure>()),
      );
      expect(controller.status, SessionStatus.authenticated);
      adapter.reply(401, {'ok': false, 'error': 'invalid'});
      await expectLater(api.currentUser('token1'), throwsA(isA<ApiFailure>()));
      await Future<void>.delayed(Duration.zero);
      expect(controller.status, SessionStatus.unauthenticated);
      expect(store.clearCalls, 1);
    },
  );

  test('A1: dos 401 simultáneos invalidan una sola vez', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    final store = ProbeStore();
    final controller = SessionController(gateway: api, store: store);
    adapter.reply(200, loginBody());
    await controller.login(email: 'a@b.co', password: 'abcdef');
    final first = adapter.defer();
    final second = adapter.defer();
    final a = api.currentUser('token1');
    final b = api.currentUser('token1');
    await Future<void>.delayed(Duration.zero);
    final denied = ResponseBody.fromString(
      jsonEncode({'ok': false}),
      401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
    first.complete(denied);
    second.complete(
      ResponseBody.fromString(
        jsonEncode({'ok': false}),
        401,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    await Future.wait([
      a.catchError((Object _) => <String, dynamic>{}),
      b.catchError((Object _) => <String, dynamic>{}),
    ]);
    await Future<void>.delayed(Duration.zero);
    expect(store.clearCalls, 1);
  });

  test(
    'A1/M4: 401 tardío de token anterior no cierra la sesión nueva',
    () async {
      final adapter = QueueAdapter();
      final api = ApiClient(
        dio: Dio()..httpClientAdapter = adapter,
        configuration: const AppConfig(matricula: 'TEST'),
      );
      final store = ProbeStore();
      final controller = SessionController(gateway: api, store: store);
      adapter.reply(200, loginBody());
      await controller.login(email: 'a@b.co', password: 'abcdef');
      final oldReply = adapter.defer();
      final oldRequest = api
          .currentUser('token1')
          .catchError((Object _) => <String, dynamic>{});
      await Future<void>.delayed(Duration.zero);
      adapter.reply(200, {'ok': true, 'cerrado': '2026-11-26T00:00:00Z'});
      await controller.logout();
      final next = loginBody()..['token'] = 'token2';
      adapter.reply(200, next);
      await controller.login(email: 'a@b.co', password: 'abcdef');
      oldReply.complete(
        ResponseBody.fromString(
          jsonEncode({'ok': false}),
          401,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      await oldRequest;
      await Future<void>.delayed(Duration.zero);
      expect(controller.status, SessionStatus.authenticated);
      expect(store.value?.token, 'token2');
    },
  );

  for (final status in [429, 500]) {
    test('A3: restore HTTP $status conserva sesión y bloquea acceso', () async {
      final adapter = QueueAdapter();
      final api = ApiClient(
        dio: Dio()..httpClientAdapter = adapter,
        configuration: const AppConfig(matricula: 'TEST'),
      );
      final store = ProbeStore(
        PersistedSession('token1', DateTime(2030), false),
      );
      final controller = SessionController(gateway: api, store: store);
      adapter.reply(status, {'ok': false, 'error': 'temporal'});
      await controller.restore();
      expect(controller.status, SessionStatus.validationPending);
      expect(store.value?.token, 'token1');
      expect(controller.canAccessPrivateArea, false);
    });
  }

  test('A3: me ambiguo conserva sesión pendiente', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    final store = ProbeStore(PersistedSession('token1', DateTime(2030), false));
    final controller = SessionController(gateway: api, store: store);
    adapter.reply(200, {'ok': true});
    await controller.restore();
    expect(controller.status, SessionStatus.validationPending);
    expect(store.value?.token, 'token1');
  });

  test('M4: restore tardío no resucita después de logout', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    final store = ProbeStore(PersistedSession('token1', DateTime(2030), false));
    final controller = SessionController(gateway: api, store: store);
    final pending = adapter.defer();
    final restore = controller.restore();
    await Future<void>.delayed(Duration.zero);
    adapter.reply(200, {'ok': true, 'cerrado': '2026-11-26T00:00:00Z'});
    await controller.logout();
    pending.complete(
      ResponseBody.fromString(
        jsonEncode({
          'ok': true,
          'usuario': {'correo': 'a@b.co'},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    await restore;
    expect(controller.status, SessionStatus.unauthenticated);
    expect(store.value, isNull);
  });

  test('M4: escritura lenta de login se borra después de logout', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    final store = SlowWriteStore();
    final controller = SessionController(gateway: api, store: store);
    adapter.reply(200, loginBody());
    final login = controller.login(email: 'a@b.co', password: 'abcdef');
    await Future<void>.delayed(Duration.zero);
    final logout = controller.logout();
    store.finishWrite.complete();
    await Future.wait([login, logout]);
    expect(controller.status, SessionStatus.unauthenticated);
    expect(store.value, isNull);
  });

  test('M2: 429 bloquea sólo la acción hasta avanzar reloj', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    var now = DateTime.utc(2026, 11, 26);
    final controller = SessionController(
      gateway: api,
      store: ProbeStore(),
      clock: () => now,
    );
    adapter.reply(429, {'ok': false, 'reintentar_en': 12});
    await controller.login(email: 'a@b.co', password: 'abcdef');
    expect(controller.isActionBlocked(AuthAction.login), true);
    final count = adapter.requests.length;
    await controller.login(email: 'a@b.co', password: 'abcdef');
    expect(adapter.requests.length, count);
    now = now.add(const Duration(seconds: 13));
    expect(controller.isActionBlocked(AuthAction.login), false);
  });

  test('B5: error observable no conserva token ni cuerpo libre', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    adapter.reply(401, {'ok': false, 'error': 'token1 secreto'});
    try {
      await api.currentUser('token1');
      fail('se esperaba 401');
    } on ApiFailure catch (error) {
      expect(error.toString(), isNot(contains('token1')));
      expect(error.message, isNull);
      expect(error.kind, ApiFailureKind.unauthorized);
    }
  });

  test('N2: 429 de me bloquea reintento hasta Retry-After', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    var now = DateTime.utc(2026, 11, 26);
    final controller = SessionController(
      gateway: api,
      store: ProbeStore(PersistedSession('token1', DateTime(2030), false)),
      clock: () => now,
    );
    adapter.reply(
      429,
      {'ok': false},
      headers: {
        'retry-after': ['17'],
      },
    );
    await controller.restore();
    expect(controller.status, SessionStatus.validationPending);
    expect(controller.isValidationBlocked, true);
    expect(controller.message, contains('17'));
    final count = adapter.requests.length;
    await controller.retryPending();
    expect(adapter.requests.length, count);
    now = now.add(const Duration(seconds: 18));
    adapter.reply(200, {
      'ok': true,
      'usuario': {'correo': 'a@b.co'},
    });
    await controller.retryPending();
    expect(controller.status, SessionStatus.authenticated);
  });

  test('M2: 429 de login bloquea también registro y recuperación', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    var now = DateTime.utc(2026, 11, 26);
    final controller = SessionController(
      gateway: api,
      store: ProbeStore(),
      clock: () => now,
    );
    adapter.reply(429, {'ok': false, 'reintentar_en': 10});
    await controller.login(email: 'a@b.co', password: 'abcdef');
    final count = adapter.requests.length;
    await controller.register(
      email: 'a@b.co',
      firstName: 'A',
      lastName: 'B',
      password: 'abcdef',
    );
    await controller.resetPassword(email: 'a@b.co');
    expect(adapter.requests.length, count);
    expect(controller.isActionBlocked(AuthAction.register), true);
    expect(controller.isActionBlocked(AuthAction.reset), true);
    now = now.add(const Duration(seconds: 11));
    expect(controller.isActionBlocked(AuthAction.register), false);
  });

  test('H1.D: 401 en cambio mediante ApiClient invalida sesión', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    final store = ProbeStore();
    final controller = SessionController(gateway: api, store: store);
    adapter.reply(200, loginBody());
    await controller.login(email: 'a@b.co', password: 'abcdef');
    adapter.reply(401, {'ok': false});
    await controller.changePassword(
      newPassword: 'nueva123',
      currentPassword: 'abcdef',
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.status, SessionStatus.unauthenticated);
    expect(store.value, isNull);
  });

  test(
    'H1.D: cambio obligatorio exitoso persiste false tras revalidar',
    () async {
      final adapter = QueueAdapter();
      final api = ApiClient(
        dio: Dio()..httpClientAdapter = adapter,
        configuration: const AppConfig(matricula: 'TEST'),
      );
      final store = ProbeStore();
      final controller = SessionController(gateway: api, store: store);
      adapter.reply(200, loginBody()..['debe_cambiar_clave'] = true);
      await controller.login(email: 'a@b.co', password: 'abcdef');
      expect(controller.status, SessionStatus.passwordChangeRequired);
      adapter.reply(200, {'ok': true, 'mensaje': 'actualizada'});
      adapter.reply(200, {
        'ok': true,
        'usuario': {'correo': 'a@b.co'},
      });
      await controller.changePassword(newPassword: 'nueva123');
      expect(adapter.requests.take(3).map((request) => request.uri.path), [
        '/apix/auth/login',
        '/apix/auth/cambiar-clave',
        '/apix/auth/me',
      ]);
      expect(controller.status, SessionStatus.authenticated);
      expect(store.value?.mustChangePassword, false);
    },
  );

  for (final response in [401, 200]) {
    test(
      'H1.D: revalidación $response tras cambio no concede acceso ambiguo',
      () async {
        final adapter = QueueAdapter();
        final api = ApiClient(
          dio: Dio()..httpClientAdapter = adapter,
          configuration: const AppConfig(matricula: 'TEST'),
        );
        final controller = SessionController(gateway: api, store: ProbeStore());
        adapter.reply(200, loginBody()..['debe_cambiar_clave'] = true);
        await controller.login(email: 'a@b.co', password: 'abcdef');
        adapter.reply(200, {'ok': true});
        adapter.reply(response, response == 401 ? {'ok': false} : {'ok': true});
        await controller.changePassword(newPassword: 'nueva123');
        await Future<void>.delayed(Duration.zero);
        expect(controller.canAccessPrivateArea, false);
        expect(
          controller.status,
          response == 401
              ? SessionStatus.unauthenticated
              : SessionStatus.validationPending,
        );
      },
    );
  }

  test('H1.D: expiración antes del envío no usa adaptador HTTP', () async {
    final adapter = QueueAdapter();
    var now = DateTime.utc(2029, 12, 31);
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
      clock: () => now,
    );
    final controller = SessionController(
      gateway: api,
      store: ProbeStore(),
      clock: () => now,
    );
    adapter.reply(200, loginBody());
    await controller.login(email: 'a@b.co', password: 'abcdef');
    now = DateTime.utc(2030, 1, 2);
    final count = adapter.requests.length;
    await expectLater(api.currentUser('token1'), throwsA(isA<ApiFailure>()));
    expect(adapter.requests.length, count);
    await Future<void>.delayed(Duration.zero);
    expect(controller.status, SessionStatus.unauthenticated);
  });

  test(
    'H1.D: revalidación tras cambio respeta 429 y espera local de 60 s',
    () async {
      final adapter = QueueAdapter();
      final api = ApiClient(
        dio: Dio()..httpClientAdapter = adapter,
        configuration: const AppConfig(matricula: 'TEST'),
      );
      final controller = SessionController(gateway: api, store: ProbeStore());
      adapter.reply(200, loginBody());
      await controller.login(email: 'a@b.co', password: 'abcdef');
      adapter.reply(200, {'ok': true});
      adapter.reply(429, {'ok': false});
      await controller.changePassword(
        newPassword: 'nueva123',
        currentPassword: 'abcdef',
      );
      expect(controller.status, SessionStatus.validationPending);
      expect(controller.isValidationBlocked, true);
      expect(controller.message, contains('60'));
      final count = adapter.requests.length;
      await controller.retryPending();
      expect(adapter.requests.length, count);
    },
  );

  test(
    'H2: consulta privada usa token, parámetros y bloquea tras logout',
    () async {
      final adapter = QueueAdapter();
      final api = ApiClient(
        dio: Dio()..httpClientAdapter = adapter,
        configuration: const AppConfig(matricula: 'TEST'),
      );
      final controller = SessionController(gateway: api, store: ProbeStore());
      adapter.reply(200, loginBody());
      await controller.login(email: 'a@b.co', password: 'abcdef');
      adapter.reply(200, {'ok': true, 'clientes': []});
      final result = await controller.requestPrivate(
        method: 'GET',
        path: '/apix/clientes',
        query: {'q': 'prueba', 'pagina': 2},
      );
      expect(result['clientes'], isEmpty);
      expect(adapter.requests.last.headers['Authorization'], 'token1');
      expect(adapter.requests.last.uri.queryParameters['q'], 'prueba');
      expect(adapter.requests.last.uri.queryParameters['pagina'], '2');
      adapter.reply(200, {'ok': true});
      await controller.logout();
      final count = adapter.requests.length;
      await expectLater(
        controller.requestPrivate(method: 'GET', path: '/apix/clientes'),
        throwsA(isA<ApiFailure>()),
      );
      expect(adapter.requests.length, count);
    },
  );

  test('H2: 401 de clientes invalida sesión y solicitudes tardías', () async {
    final adapter = QueueAdapter();
    final api = ApiClient(
      dio: Dio()..httpClientAdapter = adapter,
      configuration: const AppConfig(matricula: 'TEST'),
    );
    final controller = SessionController(gateway: api, store: ProbeStore());
    adapter.reply(200, loginBody());
    await controller.login(email: 'a@b.co', password: 'abcdef');
    final pendingResponse = adapter.defer();
    final pending = controller.requestPrivate(
      method: 'GET',
      path: '/apix/clientes',
    );
    await Future<void>.delayed(Duration.zero);
    adapter.reply(401, {'ok': false});
    await expectLater(
      controller.requestPrivate(method: 'GET', path: '/apix/productos'),
      throwsA(isA<ApiFailure>()),
    );
    pendingResponse.complete(
      ResponseBody.fromString(
        jsonEncode({'ok': true, 'clientes': []}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    await expectLater(pending, throwsA(isA<ApiFailure>()));
    await Future<void>.delayed(Duration.zero);
    expect(controller.status, SessionStatus.unauthenticated);
  });
}

Map<String, Object> loginBody() => {
  'ok': true,
  'token': 'token1',
  'expira': '2030-01-01T00:00:00Z',
  'debe_cambiar_clave': false,
  'usuario': {'correo': 'a@b.co'},
};

class ProbeStore implements SessionStore {
  ProbeStore([this.value]);
  PersistedSession? value;
  int clearCalls = 0;
  @override
  Future<void> clear() async {
    clearCalls++;
    value = null;
  }

  @override
  Future<PersistedSession?> read() async => value;
  @override
  Future<void> write(PersistedSession session) async {
    value = session;
  }
}

class SlowWriteStore extends ProbeStore {
  final finishWrite = Completer<void>();
  @override
  Future<void> write(PersistedSession session) async {
    await finishWrite.future;
    value = session;
  }
}

class QueueAdapter implements HttpClientAdapter {
  final _responses = <Future<ResponseBody>>[];
  final requests = <RequestOptions>[];
  void reply(int status, Object data, {Map<String, List<String>>? headers}) =>
      _responses.add(
        Future.value(
          ResponseBody.fromString(
            jsonEncode(data),
            status,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
              ...?headers,
            },
          ),
        ),
      );
  Completer<ResponseBody> defer() {
    final value = Completer<ResponseBody>();
    _responses.add(value.future);
    return value;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return _responses.removeAt(0);
  }

  @override
  void close({bool force = false}) {}
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:factura_rd/core/api/api_client.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/features/auth/auth_gateway.dart';
import 'package:factura_rd/features/auth/session_controller.dart';
import 'package:factura_rd/features/auth/session_store.dart';

void main() {
  test(
    'una sesión expirada se elimina sin solicitar recursos privados',
    () async {
      final gateway = FakeGateway()..loginResult = _session(token: 'nuevo');
      final store = MemoryStore(
        PersistedSession('viejo', DateTime(2020), false),
      );
      final controller = SessionController(gateway: gateway, store: store);

      await controller.restore();

      expect(controller.status, SessionStatus.unauthenticated);
      expect(gateway.meCalls, 0);
      expect(store.clearCalls, 1);
    },
  );

  test(
    'restaura y mantiene bloqueo de cambio obligatorio tras validar me',
    () async {
      final gateway = FakeGateway()
        ..meResult = {'correo': 'persona@example.test'};
      final store = MemoryStore(
        PersistedSession('actual', DateTime(2030), true),
      );
      final controller = SessionController(gateway: gateway, store: store);

      await controller.restore();

      expect(controller.status, SessionStatus.passwordChangeRequired);
      expect(gateway.meCalls, 1);
    },
  );

  test('un error de red durante restauración no abre áreas privadas', () async {
    final gateway = FakeGateway()
      ..meError = const ApiFailure(ApiFailureKind.network);
    final controller = SessionController(
      gateway: gateway,
      store: MemoryStore(PersistedSession('actual', DateTime(2030), false)),
    );

    await controller.restore();

    expect(controller.status, SessionStatus.validationPending);
    expect(controller.canAccessPrivateArea, isFalse);
  });

  test(
    'login persiste una respuesta válida y entra a sesión autenticada',
    () async {
      final gateway = FakeGateway()..loginResult = _session();
      final store = MemoryStore(null);
      final controller = SessionController(gateway: gateway, store: store);

      await controller.login(
        email: 'persona@example.test',
        password: 'secreto1',
      );

      expect(controller.status, SessionStatus.authenticated);
      expect(store.value?.token, 'nuevo');
    },
  );

  test(
    'fallo de almacenamiento tras login no concede acceso privado',
    () async {
      final gateway = FakeGateway()..loginResult = _session();
      final controller = SessionController(
        gateway: gateway,
        store: MemoryStore(null, failWrite: true),
      );

      await controller.login(
        email: 'persona@example.test',
        password: 'secreto1',
      );

      expect(controller.status, SessionStatus.unauthenticated);
      expect(controller.canAccessPrivateArea, isFalse);
    },
  );

  test('logout limpia localmente incluso cuando el API no responde', () async {
    final gateway = FakeGateway()
      ..loginResult = _session()
      ..logoutError = const ApiFailure(ApiFailureKind.network);
    final store = MemoryStore(null);
    final controller = SessionController(gateway: gateway, store: store);
    await controller.login(email: 'persona@example.test', password: 'secreto1');

    await controller.logout();

    expect(controller.status, SessionStatus.unauthenticated);
    expect(store.clearCalls, 1);
  });

  test(
    'B1: fallo de borrado mantiene acceso bloqueado y no afirma cierre exitoso',
    () async {
      final gateway = FakeGateway()..loginResult = _session();
      final store = MemoryStore(null, failClear: true);
      final controller = SessionController(gateway: gateway, store: store);
      await controller.login(
        email: 'persona@example.test',
        password: 'secreto1',
      );
      await controller.logout();
      expect(controller.status, SessionStatus.storageFailure);
      expect(controller.canAccessPrivateArea, false);
      expect(store.value, isNotNull);
    },
  );

  test(
    'M1: al regresar a primer plano se invalida una sesión vencida',
    () async {
      var now = DateTime.utc(2029, 12, 31);
      final gateway = FakeGateway()..loginResult = _session();
      final store = MemoryStore(null);
      final controller = SessionController(
        gateway: gateway,
        store: store,
        clock: () => now,
      );
      await controller.login(
        email: 'persona@example.test',
        password: 'secreto1',
      );
      now = DateTime.utc(2030, 1, 2);
      await controller.onForeground();
      expect(controller.status, SessionStatus.unauthenticated);
      expect(store.value, isNull);
    },
  );

  test('M3: registro, reset y cambio no se envían dos veces', () async {
    final gateway = FakeGateway()..registerWait = Completer<void>();
    final controller = SessionController(
      gateway: gateway,
      store: MemoryStore(null),
    );
    await controller.restore();
    final register = controller.register(
      email: 'a@b.co',
      firstName: 'A',
      lastName: 'B',
      password: 'abcdef',
    );
    await controller.register(
      email: 'a@b.co',
      firstName: 'A',
      lastName: 'B',
      password: 'abcdef',
    );
    expect(gateway.registerCalls, 1);
    gateway.registerWait!.complete();
    await register;

    gateway.resetWait = Completer<String>();
    final reset = controller.resetPassword(email: 'a@b.co');
    await controller.resetPassword(email: 'a@b.co');
    expect(gateway.resetCalls, 1);
    gateway.resetWait!.complete('temporal');
    await reset;

    gateway.loginResult = _session();
    await controller.login(email: 'a@b.co', password: 'abcdef');
    gateway.changeWait = Completer<void>();
    final change = controller.changePassword(
      newPassword: 'nueva123',
      currentPassword: 'abcdef',
    );
    await controller.changePassword(
      newPassword: 'nueva123',
      currentPassword: 'abcdef',
    );
    expect(gateway.changeCalls, 1);
    gateway.changeWait!.complete();
    await change;
  });

  test('M4: login anterior no sobrescribe una sesión nueva', () async {
    final gateway = FakeGateway()..loginWait = Completer<ApiSession>();
    final store = MemoryStore(null);
    final controller = SessionController(gateway: gateway, store: store);
    final first = controller.login(email: 'a@b.co', password: 'abcdef');
    await controller.logout();
    gateway.loginWait = null;
    gateway.loginResult = _session(token: 'nuevo');
    await controller.login(email: 'a@b.co', password: 'abcdef');
    gateway.previousLogin!.complete(_session(token: 'viejo'));
    await first;
    expect(controller.status, SessionStatus.authenticated);
    expect(store.value?.token, 'nuevo');
  });

  test('M4: resultado tras dispose no escribe sesión', () async {
    final gateway = FakeGateway()..loginWait = Completer<ApiSession>();
    final store = MemoryStore(null);
    final controller = SessionController(gateway: gateway, store: store);
    final pending = controller.login(email: 'a@b.co', password: 'abcdef');
    controller.dispose();
    gateway.loginWait!.complete(_session());
    await pending;
    expect(store.value, isNull);
  });

  test(
    'M3/M4: logout durante cambio pendiente conserva cierre local',
    () async {
      final gateway = FakeGateway()
        ..loginResult = _session()
        ..changeWait = Completer<void>();
      final store = MemoryStore(null);
      final controller = SessionController(gateway: gateway, store: store);
      await controller.login(email: 'a@b.co', password: 'abcdef');
      final change = controller.changePassword(
        newPassword: 'nueva123',
        currentPassword: 'abcdef',
      );
      await controller.logout();
      gateway.changeWait!.complete();
      await change;
      expect(controller.status, SessionStatus.unauthenticated);
      expect(store.value, isNull);
    },
  );

  test(
    'M5: mensajes distinguen credenciales, matrícula y correo ausente',
    () async {
      final gateway = FakeGateway()
        ..loginError = const ApiFailure(ApiFailureKind.unauthorized);
      final controller = SessionController(
        gateway: gateway,
        store: MemoryStore(null),
      );
      await controller.restore();
      await controller.login(email: 'a@b.co', password: 'abcdef');
      expect(controller.message, contains('Correo o contraseña'));
      gateway.registerError = const ApiFailure(ApiFailureKind.unauthorized);
      await controller.register(
        email: 'a@b.co',
        firstName: 'A',
        lastName: 'B',
        password: 'abcdef',
      );
      expect(controller.message, contains('matrícula'));
      gateway.resetError = const ApiFailure(ApiFailureKind.notFound);
      await controller.resetPassword(email: 'a@b.co');
      expect(controller.message, contains('No existe una cuenta'));
    },
  );

  test('M3: dos logout simultáneos limpian una sola vez', () async {
    final gateway = FakeGateway()..loginResult = _session();
    final store = MemoryStore(null);
    final controller = SessionController(gateway: gateway, store: store);
    await controller.login(email: 'a@b.co', password: 'abcdef');
    await Future.wait([controller.logout(), controller.logout()]);
    expect(store.clearCalls, 1);
    expect(gateway.logoutCalls, 1);
  });

  test(
    'M1: temporizador activo revoca sesión vencida sin consultar API',
    () async {
      var now = DateTime.utc(2029, 12, 31);
      late ManualTimer timer;
      final gateway = FakeGateway()..loginResult = _session();
      final store = MemoryStore(null);
      final controller = SessionController(
        gateway: gateway,
        store: store,
        clock: () => now,
        timerFactory: (delay, callback) => timer = ManualTimer(callback),
      );
      await controller.login(email: 'a@b.co', password: 'abcdef');
      now = DateTime.utc(2030, 1, 2);
      timer.fire();
      await Future<void>.delayed(Duration.zero);
      expect(controller.status, SessionStatus.unauthenticated);
      expect(store.value, isNull);
      expect(gateway.meCalls, 0);
    },
  );

  test(
    'N3: fallo remoto y borrado pendiente reintenta sólo eliminación',
    () async {
      final gateway = FakeGateway()
        ..loginResult = _session()
        ..logoutError = const ApiFailure(ApiFailureKind.network);
      final store = MemoryStore(null, failClear: true);
      final controller = SessionController(gateway: gateway, store: store);
      await controller.login(email: 'a@b.co', password: 'abcdef');
      await controller.logout();
      expect(controller.status, SessionStatus.storageFailure);
      expect(store.marker, true);
      final reads = store.readCalls;
      store.failClear = false;
      await controller.retryPending();
      expect(store.readCalls, reads);
      expect(gateway.meCalls, 0);
      expect(store.value, isNull);
      expect(store.marker, false);
      expect(controller.status, SessionStatus.unauthenticated);
    },
  );

  test('N3: reinicio con invalidación pendiente no consulta auth/me', () async {
    final gateway = FakeGateway()
      ..loginResult = _session()
      ..logoutError = const ApiFailure(ApiFailureKind.network);
    final store = MemoryStore(null, failClear: true);
    final first = SessionController(gateway: gateway, store: store);
    await first.login(email: 'a@b.co', password: 'abcdef');
    await first.logout();
    final rebooted = SessionController(gateway: gateway, store: store);
    await rebooted.restore();
    expect(rebooted.status, SessionStatus.storageFailure);
    expect(gateway.meCalls, 0);
    store.failClear = false;
    await rebooted.retryPending();
    expect(rebooted.status, SessionStatus.unauthenticated);
    expect(store.value, isNull);
  });
}

ApiSession _session({String token = 'nuevo'}) => ApiSession(
  token: token,
  expiresAt: DateTime(2030),
  mustChangePassword: false,
  user: const {'correo': 'persona@example.test'},
);

class FakeGateway implements AuthGateway {
  ApiSession? loginResult;
  Map<String, dynamic>? meResult;
  ApiFailure? meError;
  ApiFailure? logoutError;
  ApiFailure? loginError;
  ApiFailure? registerError;
  ApiFailure? resetError;
  int meCalls = 0;
  int registerCalls = 0;
  int resetCalls = 0;
  int changeCalls = 0;
  int logoutCalls = 0;
  Completer<void>? registerWait;
  Completer<String>? resetWait;
  Completer<void>? changeWait;
  Completer<ApiSession>? loginWait;
  Completer<ApiSession>? previousLogin;

  @override
  Future<void> changePassword({
    required String token,
    required String newPassword,
    String? currentPassword,
  }) async {
    changeCalls++;
    await changeWait?.future;
  }

  @override
  Future<Map<String, dynamic>> currentUser(String token) async {
    meCalls++;
    if (meError != null) throw meError!;
    return meResult ?? const {};
  }

  @override
  Future<ApiSession> login({
    required String email,
    required String password,
  }) async {
    if (loginError != null) throw loginError!;
    if (loginWait != null) {
      previousLogin = loginWait;
      return loginWait!.future;
    }
    return loginResult!;
  }

  @override
  Future<void> logout(String token) async {
    logoutCalls++;
    if (logoutError != null) throw logoutError!;
  }

  @override
  Future<void> register({
    required String email,
    required String firstName,
    required String lastName,
    required String password,
  }) async {
    registerCalls++;
    if (registerError != null) throw registerError!;
    await registerWait?.future;
  }

  @override
  Future<String> resetPassword({required String email}) async {
    resetCalls++;
    if (resetError != null) throw resetError!;
    return await (resetWait?.future ?? Future.value('temporal'));
  }
}

class MemoryStore implements SessionStore, InvalidationMarkerStore {
  MemoryStore(this.value, {this.failWrite = false, this.failClear = false});

  PersistedSession? value;
  final bool failWrite;
  bool failClear;
  int clearCalls = 0;
  int readCalls = 0;
  bool marker = false;

  @override
  Future<bool> hasInvalidationPending() async => marker;
  @override
  Future<void> markInvalidationPending() async {
    marker = true;
  }

  @override
  Future<void> clearInvalidationPending() async {
    marker = false;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    if (failClear) throw StateError('storage');
    value = null;
  }

  @override
  Future<PersistedSession?> read() async {
    readCalls++;
    return value;
  }

  @override
  Future<void> write(PersistedSession session) async {
    if (failWrite) throw StateError('storage');
    value = session;
  }
}

class ManualTimer implements Timer {
  ManualTimer(this.callback);
  final void Function() callback;
  bool active = true;
  void fire() {
    if (active) {
      active = false;
      callback();
    }
  }

  @override
  void cancel() {
    active = false;
  }

  @override
  bool get isActive => active;
  @override
  int get tick => active ? 0 : 1;
}

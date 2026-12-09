import 'dart:async';

import 'package:factura_rd/app.dart';
import 'package:factura_rd/core/api/api_client.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/auth/auth_gateway.dart';
import 'package:factura_rd/features/auth/session_controller.dart';
import 'package:factura_rd/features/auth/session_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('H7: en horizontal cuenta desplaza controles sobre navegación', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gateway = DelayedGateway()..immediate = true;
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await controller.login(email: 'persona@example.test', password: 'secreto1');
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Cerrar sesión'),
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('Cerrar sesión')).dy,
      lessThan(tester.getTopLeft(find.byType(NavigationBar)).dy),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('H2: navegación privada y logout vuelve al login', (
    tester,
  ) async {
    final gateway = DelayedGateway()..immediate = true;
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await controller.login(email: 'persona@example.test', password: 'secreto1');
    final private = NavigationPrivateApi();
    await tester.pumpWidget(
      FacturaRdApp(controller: controller, privateApi: private),
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.byIcon(Icons.people_outline));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no hay clientes.'), findsOneWidget);
    expect(find.byKey(const Key('h2-list-error')), findsNothing);
    await tester.tap(find.byIcon(Icons.inventory_2_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no hay productos.'), findsOneWidget);
    expect(find.byKey(const Key('h2-list-error')), findsNothing);
    expect(private.calls, ['GET /apix/clientes', 'GET /apix/productos']);
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Iniciar sesión'), findsWidgets);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('A2: cuenta abre cambio voluntario con confirmación y regreso', (
    tester,
  ) async {
    final gateway = DelayedGateway()..immediate = true;
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await controller.login(email: 'persona@example.test', password: 'secreto1');
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    expect(find.text('Sesión autenticada'), findsOneWidget);
    await tester.tap(find.text('Cambiar contraseña'));
    await tester.pump();
    expect(find.text('Contraseña actual'), findsOneWidget);
    expect(find.text('Confirmar contraseña nueva'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pump();
    expect(find.text('Sesión autenticada'), findsOneWidget);
  });
  testWidgets(
    'A2: cambio voluntario envía actual y nueva sólo con confirmación',
    (tester) async {
      final gateway = DelayedGateway()..immediate = true;
      final controller = SessionController(
        gateway: gateway,
        store: EmptyStore(),
      );
      await controller.restore();
      await controller.login(
        email: 'persona@example.test',
        password: 'secreto1',
      );
      await tester.pumpWidget(FacturaRdApp(controller: controller));
      await tester.tap(find.text('Cambiar contraseña'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña actual'),
        'secreto1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nueva contraseña'),
        'nueva123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar contraseña nueva'),
        'distinta',
      );
      await tester.tap(find.text('Actualizar contraseña'));
      await tester.pump();
      expect(gateway.changeCalls, 0);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar contraseña nueva'),
        'nueva123',
      );
      await tester.tap(find.text('Actualizar contraseña'));
      await tester.pump();
      expect(gateway.changeCalls, 1);
      expect(gateway.lastCurrent, 'secreto1');
      expect(gateway.lastNew, 'nueva123');
      expect(find.text('Sesión autenticada'), findsOneWidget);
      expect(find.text('Contraseña actual'), findsNothing);
      expect(find.text('Contraseña actualizada.'), findsOneWidget);
    },
  );

  testWidgets('A2: fallo remoto de cambio mantiene formulario visible', (
    tester,
  ) async {
    final gateway = DelayedGateway()
      ..immediate = true
      ..changeError = const ApiFailure(ApiFailureKind.validation);
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await controller.login(email: 'persona@example.test', password: 'secreto1');
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    await tester.tap(find.text('Cambiar contraseña'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contraseña actual'),
      'secreto1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nueva contraseña'),
      'nueva123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirmar contraseña nueva'),
      'nueva123',
    );
    await tester.tap(find.text('Actualizar contraseña'));
    await tester.pump();
    expect(
      find.widgetWithText(TextFormField, 'Contraseña actual'),
      findsOneWidget,
    );
    expect(find.textContaining('Revisa los datos'), findsOneWidget);
  });

  testWidgets('M6: cambio obligatorio ofrece logout y bloquea cuenta', (
    tester,
  ) async {
    final gateway = DelayedGateway()
      ..immediate = true
      ..forced = true;
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await controller.login(email: 'persona@example.test', password: 'secreto1');
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    expect(find.text('Debes cambiar tu contraseña'), findsOneWidget);
    expect(find.text('Sesión autenticada'), findsNothing);
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pump();
    expect(controller.status, SessionStatus.unauthenticated);
  });
  testWidgets(
    'B9: registro exige confirmación y llega al gateway una sola vez',
    (tester) async {
      final gateway = DelayedGateway();
      final controller = SessionController(
        gateway: gateway,
        store: EmptyStore(),
      );
      await controller.restore();
      await tester.pumpWidget(FacturaRdApp(controller: controller));
      await tester.tap(find.text('Crear cuenta'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'persona@example.test',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre'),
        'Ada',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Apellido'),
        'Lovelace',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'),
        'secreto1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar contraseña'),
        'distinta',
      );
      await tester.tap(find.text('Registrarme'));
      await tester.pump();
      expect(gateway.registerCalls, 0);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmar contraseña'),
        'secreto1',
      );
      await tester.tap(find.text('Registrarme'));
      await tester.pump();
      expect(gateway.registerCalls, 1);
    },
  );

  testWidgets('UX01: registro confirma, limpia y vuelve a login sin reenvío', (
    tester,
  ) async {
    final wait = Completer<void>();
    final gateway = DelayedGateway()..registerWait = wait;
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    await _fillRegistration(tester);
    final password = tester
        .widget<TextFormField>(find.widgetWithText(TextFormField, 'Contraseña'))
        .controller!;
    final confirmation = tester
        .widget<TextFormField>(
          find.widgetWithText(TextFormField, 'Confirmar contraseña'),
        )
        .controller!;
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('Registrarme'));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Registrarme'),
          )
          .onPressed,
      isNull,
    );
    expect(gateway.registerCalls, 1);

    wait.complete();
    await tester.pump();
    expect(find.text('Cuenta creada'), findsOneWidget);
    expect(find.text('Registrarme'), findsNothing);
    expect(password.text, isEmpty);
    expect(confirmation.text, isEmpty);
    expect(gateway.registerCalls, 1);
    await tester.pump(const Duration(milliseconds: 1499));
    expect(find.text('Cuenta creada'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.widgetWithText(FilledButton, 'Iniciar sesión'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('login-email')))
          .controller
          ?.text,
      'persona@example.test',
    );
    expect(controller.status, SessionStatus.unauthenticated);
    expect(gateway.loginCalls, 0);
  });

  testWidgets('UX01: 409 conserva registro para corregir el correo', (
    tester,
  ) async {
    final gateway = DelayedGateway()
      ..registerError = const ApiFailure(ApiFailureKind.conflict);
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    await _fillRegistration(tester);
    await tester.tap(find.text('Registrarme'));
    await tester.pump();
    expect(find.textContaining('Ya existe una cuenta'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Registrarme'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Registrarme'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Correo electrónico'),
      'otra@example.test',
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Crear cuenta'), findsOneWidget);
    expect(gateway.loginCalls, 0);
  });

  testWidgets('UX01: salir cancela navegación diferida tras registro', (
    tester,
  ) async {
    final gateway = DelayedGateway();
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    await _fillRegistration(tester);
    await tester.tap(find.text('Registrarme'));
    await tester.pump();
    expect(find.text('Cuenta creada'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(gateway.loginCalls, 0);
  });

  testWidgets('B3: recuperación muestra clave temporal y la elimina al salir', (
    tester,
  ) async {
    final gateway = DelayedGateway();
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    await tester.tap(find.text('Recuperar contraseña'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Correo electrónico'),
      'persona@example.test',
    );
    await tester.tap(find.text('Generar clave temporal'));
    await tester.pump();
    expect(find.text('temporal'), findsOneWidget);
    await tester.tap(find.text('Volver a iniciar sesión'));
    await tester.pump();
    expect(find.text('temporal'), findsNothing);
    expect(find.byIcon(Icons.copy), findsNothing);
  });
  testWidgets('B6: error de login conserva correo y formulario', (
    tester,
  ) async {
    final gateway = DelayedGateway()
      ..loginError = const ApiFailure(ApiFailureKind.unauthorized);
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'persona@example.test',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'secreto1');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pump();
    final field = tester.widget<TextFormField>(
      find.byKey(const Key('login-email')),
    );
    expect(field.controller?.text, 'persona@example.test');
    expect(find.textContaining('Correo o contraseña'), findsOneWidget);
  });
  testWidgets('M2: 429 muestra espera y desactiva reenvío de login', (
    tester,
  ) async {
    final gateway = DelayedGateway()
      ..loginError = const ApiFailure(
        ApiFailureKind.rateLimited,
        retryAfter: Duration(seconds: 12),
      );
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'persona@example.test',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'secreto1');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pump();
    expect(find.textContaining('segundos antes de reintentar'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Iniciar sesión'),
          )
          .onPressed,
      isNull,
    );
    expect(gateway.loginCalls, 1);
  });

  testWidgets('N2: 429 en auth/me desactiva Reintentar', (tester) async {
    final gateway = DelayedGateway()
      ..meError = const ApiFailure(
        ApiFailureKind.rateLimited,
        retryAfter: Duration(seconds: 15),
      );
    final controller = SessionController(
      gateway: gateway,
      store: SeedStore(PersistedSession('token', DateTime(2030), false)),
    );
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    expect(controller.status, SessionStatus.validationPending);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Reintentar'))
          .onPressed,
      isNull,
    );
    expect(gateway.meCalls, 1);
  });
  testWidgets('N3: fallo de lectura se distingue de validación', (
    tester,
  ) async {
    final gateway = DelayedGateway();
    final controller = SessionController(
      gateway: gateway,
      store: ReadFailureStore(),
    );
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));
    expect(controller.status, SessionStatus.storageFailure);
    expect(find.text('Lectura de sesión segura pendiente'), findsOneWidget);
    expect(find.text('Validación de sesión pendiente'), findsNothing);
    expect(gateway.meCalls, 0);
  });
  testWidgets('login valida formulario y bloquea doble envío', (tester) async {
    final gateway = DelayedGateway();
    final controller = SessionController(gateway: gateway, store: EmptyStore());
    await controller.restore();
    await tester.pumpWidget(FacturaRdApp(controller: controller));

    expect(find.text('FacturaRD'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Iniciar sesión'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pump();
    expect(find.text('Ingresa un correo válido.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('login-email')),
      'persona@example.test',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'secreto1');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pump();
    expect(gateway.loginCalls, 1);
  });
}

Future<void> _fillRegistration(WidgetTester tester) async {
  await tester.tap(find.text('Crear cuenta'));
  await tester.pump();
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Correo electrónico'),
    'persona@example.test',
  );
  await tester.enterText(find.widgetWithText(TextFormField, 'Nombre'), 'Ada');
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Apellido'),
    'Lovelace',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Contraseña'),
    'secreto1',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Confirmar contraseña'),
    'secreto1',
  );
}

class EmptyStore implements SessionStore {
  @override
  Future<void> clear() async {}

  @override
  Future<PersistedSession?> read() async => null;

  @override
  Future<void> write(PersistedSession session) async {}
}

class SeedStore extends EmptyStore {
  SeedStore(this.session);
  final PersistedSession session;
  @override
  Future<PersistedSession?> read() async => session;
}

class ReadFailureStore extends EmptyStore {
  @override
  Future<PersistedSession?> read() async => throw StateError('read failed');
}

class DelayedGateway implements AuthGateway {
  int loginCalls = 0;
  int registerCalls = 0;
  int changeCalls = 0;
  String? lastCurrent;
  String? lastNew;
  bool immediate = false;
  bool forced = false;
  ApiFailure? loginError;
  ApiFailure? changeError;
  ApiFailure? meError;
  ApiFailure? registerError;
  Completer<void>? registerWait;
  int meCalls = 0;
  final _login = Completer<ApiSession>();

  @override
  Future<void> changePassword({
    required String token,
    required String newPassword,
    String? currentPassword,
  }) async {
    changeCalls++;
    lastCurrent = currentPassword;
    lastNew = newPassword;
    if (changeError != null) throw changeError!;
  }

  @override
  Future<Map<String, dynamic>> currentUser(String token) async {
    meCalls++;
    if (meError != null) throw meError!;
    return const {};
  }

  @override
  Future<ApiSession> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    if (loginError != null) throw loginError!;
    if (immediate) {
      return ApiSession(
        token: 'test',
        expiresAt: DateTime(2030),
        mustChangePassword: forced,
        user: const {'correo': 'persona@example.test'},
      );
    }
    return _login.future;
  }

  @override
  Future<void> logout(String token) async {}

  @override
  Future<void> register({
    required String email,
    required String firstName,
    required String lastName,
    required String password,
  }) async {
    registerCalls++;
    if (registerWait != null) await registerWait!.future;
    if (registerError != null) throw registerError!;
  }

  @override
  Future<String> resetPassword({required String email}) async => 'temporal';
}

class NavigationPrivateApi extends ChangeNotifier implements PrivateApi {
  final calls = <String>[];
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
    calls.add('$method $path');
    if (method != 'GET' ||
        query?['pagina'] != 1 ||
        query?['por_pagina'] != 20 ||
        query?['q'] != '' ||
        data != null) {
      throw StateError('Solicitud privada inesperada');
    }
    if (path == '/apix/clientes') {
      return {
        'ok': true,
        'total': 0,
        'pagina': 1,
        'por_pagina': 20,
        'clientes': <Object>[],
      };
    }
    if (path == '/apix/productos') {
      return {
        'ok': true,
        'total': 0,
        'pagina': 1,
        'por_pagina': 20,
        'categorias': <Object>[],
        'productos': <Object>[],
      };
    }
    throw StateError('Ruta privada inesperada');
  }
}

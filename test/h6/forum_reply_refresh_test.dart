import 'dart:async';

import 'package:factura_rd/core/api/api_client.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/auth/auth_gateway.dart';
import 'package:factura_rd/features/auth/session_controller.dart';
import 'package:factura_rd/features/auth/session_store.dart';
import 'package:factura_rd/features/content/content_page.dart';
import 'package:factura_rd/features/content/content_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Store implements SessionStore {
  @override
  Future<PersistedSession?> read() async => null;
  @override
  Future<void> write(PersistedSession value) async {}
  @override
  Future<void> clear() async {}
}

class _Gateway implements AuthGateway {
  @override
  Future<ApiSession> login({
    required String email,
    required String password,
  }) async => ApiSession(
    token: 'sintetico',
    expiresAt: DateTime(2030),
    mustChangePassword: false,
    user: const {'id': 'u-test'},
  );
  @override
  Future<Map<String, dynamic>> currentUser(String token) async => const {
    'id': 'u-test',
  };
  @override
  Future<void> register({
    required String email,
    required String firstName,
    required String lastName,
    required String password,
  }) async {}
  @override
  Future<String> resetPassword({required String email}) async => 'sintetico';
  @override
  Future<void> changePassword({
    required String token,
    required String newPassword,
    String? currentPassword,
  }) async {}
  @override
  Future<void> logout(String token) async {}
}

class _ForumApi extends ChangeNotifier implements CourseContentApi, PrivateApi {
  int posts = 0, detailGets = 0;
  bool failPost = false, published = false;
  String questionTitle = 'Consulta de prueba';
  Completer<void>? postGate;
  @override
  bool get canAccessPrivateArea => true;
  @override
  int get sessionEpoch => 1;
  @override
  Future<Map<String, dynamic>> readCourseContent({
    required String path,
    Map<String, dynamic>? query,
  }) async {
    if (path == '/apix/foro/preguntas') {
      return {
        'ok': true,
        'total': 1,
        'preguntas': [
          {
            'id': 'q1',
            'titulo': questionTitle,
            'total_respuestas': published ? 1 : 0,
          },
        ],
      };
    }
    if (path == '/apix/foro/preguntas/q1') {
      detailGets++;
      return {
        'ok': true,
        'pregunta': {
          'id': 'q1',
          'titulo': questionTitle,
          'contenido': 'Pregunta sintética',
          'respuestas': published
              ? [
                  {'id': 'r1', 'contenido': 'Respuesta sintética'},
                ]
              : [],
        },
      };
    }
    if (path == '/apix/noticias') {
      return {'ok': true, 'total': 0, 'pagina': 1, 'noticias': []};
    }
    if (path == '/apix/videos') {
      return {
        'ok': true,
        'videos': [
          {
            'id': 'v1',
            'nombre': 'Video de prueba con un título largo para varias líneas',
            'url': 'https://www.youtube.com/watch?v=abc',
            'miniatura': null,
          },
        ],
      };
    }
    throw const ApiFailure(ApiFailureKind.notFound);
  }

  @override
  Future<Map<String, dynamic>> requestPrivate({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  }) async {
    posts++;
    if (postGate != null) {
      await postGate!.future;
    }
    if (failPost) {
      throw const ApiFailure(ApiFailureKind.validation, statusCode: 422);
    }
    published = true;
    return const {}; // HTTP 201: el cuerpo POST no tiene contrato requerido.
  }
}

Future<(SessionController, _ForumApi)> _openDetail(WidgetTester tester) async {
  final session = SessionController(gateway: _Gateway(), store: _Store());
  await session.restore();
  await session.login(email: 'persona@example.test', password: 'sintetico');
  final api = _ForumApi();
  await tester.pumpWidget(
    ChangeNotifierProvider<SessionController>.value(
      value: session,
      child: MaterialApp(
        home: ContentPage(repository: ContentRepository(api, api)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Foro'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Consulta de prueba'));
  await tester.pumpAndSettle();
  expect(api.detailGets, 1);
  await tester.tap(find.text('Responder'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byType(TextFormField).last,
    'Respuesta sintética',
  );
  return (session, api);
}

void main() {
  testWidgets(
    'H7: contenido limita títulos y conserva miniatura con texto ampliado',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 360));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = SessionController(gateway: _Gateway(), store: _Store());
      await session.restore();
      await session.login(email: 'persona@example.test', password: 'sintetico');
      final api = _ForumApi()
        ..questionTitle =
            'Consulta de prueba con un título muy largo para el espacio disponible en horizontal';
      await tester.pumpWidget(
        ChangeNotifierProvider<SessionController>.value(
          value: session,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            ),
            home: ContentPage(repository: ContentRepository(api, api)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Videos'));
      await tester.pumpAndSettle();
      final videoTile = tester.widget<ListTile>(find.byType(ListTile).first);
      expect((videoTile.title! as Text).maxLines, 2);
      expect(
        tester.getSize(find.byIcon(Icons.image_not_supported_outlined)).width,
        56,
      );
      await tester.tap(find.text('Foro'));
      await tester.pumpAndSettle();
      final forumTile = tester.widget<ListTile>(find.byType(ListTile).first);
      expect((forumTile.title! as Text).maxLines, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
    },
  );
  testWidgets(
    'HTTP 201: un POST, GET nuevo y respuesta visible en el detalle',
    (tester) async {
      final (session, api) = await _openDetail(tester);
      await tester.tap(find.text('Publicar'));
      await tester.pumpAndSettle();
      expect(api.posts, 1);
      expect(api.detailGets, 2);
      expect(find.text('Respuesta sintética'), findsOneWidget);
      expect(find.text('Respuesta publicada'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
    },
  );

  testWidgets('POST fallido conserva formulario y no hace GET de éxito', (
    tester,
  ) async {
    final (session, api) = await _openDetail(tester);
    api.failPost = true;
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    expect(api.posts, 1);
    expect(api.detailGets, 1);
    expect(find.text('Revisa los datos ingresados.'), findsOneWidget);
    expect(find.text('Respuesta publicada'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
  });

  testWidgets('doble toque durante POST pendiente no duplica publicación', (
    tester,
  ) async {
    final (session, api) = await _openDetail(tester);
    api.postGate = Completer<void>();
    await tester.tap(find.text('Publicar'));
    await tester.pump();
    expect(api.posts, 1);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Publicar'))
          .onPressed,
      isNull,
    );
    api.postGate!.complete();
    await tester.pumpAndSettle();
    expect(api.posts, 1);
    expect(api.detailGets, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
  });
}

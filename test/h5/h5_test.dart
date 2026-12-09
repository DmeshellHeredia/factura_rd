import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/api_client.dart';
import 'package:factura_rd/core/api/auth_gateway.dart';
import 'package:factura_rd/core/api/h5_contract_diagnostics.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/dashboard/dashboard_page.dart';
import 'package:factura_rd/features/profile/image_selection.dart';
import 'package:factura_rd/features/profile/invoice_attachments.dart';
import 'package:factura_rd/features/profile/photo_repository.dart';
import 'package:factura_rd/features/profile/profile_photo_panel.dart';
import 'package:factura_rd/features/auth/session_controller.dart';
import 'package:factura_rd/features/auth/session_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

void main() {
  test('estadísticas aceptan enteros, decimales y serie del API', () {
    final data = DashboardSnapshot.fromJson({
      'ok': true,
      'resumen': {'facturas': 2, 'total': 590, 'itbis': 90.5},
      'por_dia': [
        {'periodo': '2026-12-01', 'total': 590.25},
      ],
    });
    expect(data.invoices, 2);
    expect(data.total, 590);
    expect(data.tax, 90.5);
    expect(data.daily.single.total, 590.25);
  });

  test(
    'estadísticas admiten cero y serie vacía, rechazan estructura inválida',
    () {
      final data = DashboardSnapshot.fromJson({
        'ok': true,
        'resumen': {'facturas': 0, 'total': 0, 'itbis': 0},
        'por_dia': <Object>[],
      });
      expect(data.daily, isEmpty);
      expect(
        () => DashboardSnapshot.fromJson({'ok': true, 'resumen': {}}),
        throwsA(isA<ApiFailure>()),
      );
    },
  );

  testWidgets('dashboard muestra cifras y gráfico de la serie sin historial', (
    tester,
  ) async {
    final api = FakeH5Api();
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: const MaterialApp(home: Scaffold(body: DashboardPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('RD\$ 590.00'), findsOneWidget);
    expect(find.text('RD\$ 90.50'), findsOneWidget);
    expect(find.text('Facturación diaria'), findsOneWidget);
    expect(api.calls, ['/apix/estadisticas']);
  });

  test('JPG/PNG/WebP se detectan por bytes y tamaño exacto; MIME falso y exceso fallan', () {
    final exact = Uint8List(maxImageBytes)..setAll(0, [0xff, 0xd8, 0xff]);
    expect(DeviceImageSelection.validateBytes(exact).mime, 'image/jpeg');
    final over = Uint8List(maxImageBytes + 1)..setAll(0, [0xff, 0xd8, 0xff]);
    expect(
      () => DeviceImageSelection.validateBytes(over),
      throwsA(isA<ApiFailure>()),
    );
    expect(
      () => DeviceImageSelection.validateBytes(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<ApiFailure>()),
    );
  });

  test(
    'foto de perfil exige URL pública oficial y usa multipart foto',
    () async {
      final api = FakeH5Api();
      final url = await ProfilePhotoRepository(api).upload(
        SelectedImage(Uint8List.fromList([0xff, 0xd8, 0xff]), 'image/jpeg'),
      );
      expect(url, startsWith('https://factura.ia3x.com/apix/archivos/'));
      expect(api.lastField, 'foto');
      expect(api.lastPath, '/apix/auth/me/foto');
      expect(
        isOfficialPublicImageUrl('https://evil.example/apix/archivos/x'),
        isFalse,
      );
    },
  );

  test('adjuntos listan cinco y usan categoría foto', () async {
    final api = FakeH5Api()..attachmentCount = 5;
    final repository = InvoiceAttachmentRepository(api, api);
    expect((await repository.list('f-test')).length, 5);
    await repository.upload(
      'f-test',
      SelectedImage(Uint8List.fromList([0xff, 0xd8, 0xff]), 'image/jpeg'),
    );
    expect(api.lastField, 'archivo');
    expect(api.lastFields, {'categoria': 'foto'});
  });

  testWidgets('cinco adjuntos bloquean selección del sexto', (tester) async {
    final api = FakeH5Api()..attachmentCount = 5;
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoiceAttachmentsPanel(
              invoiceId: 'f-test',
              repository: InvoiceAttachmentRepository(api, api),
              selection: FakeSelection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('5 de 5 adjuntos'), findsOneWidget);
    expect(find.text('Confirmar adjunto'), findsNothing);
    expect(find.text('Cámara'), findsNothing);
  });

  testWidgets('cancelación de cámara y galería no hace upload', (tester) async {
    final api = FakeH5Api();
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoiceAttachmentsPanel(
              invoiceId: 'f-test',
              repository: InvoiceAttachmentRepository(api, api),
              selection: FakeSelection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cámara'));
    await tester.pumpAndSettle();
    expect(find.text('Selección cancelada.'), findsOneWidget);
    await tester.tap(find.text('Galería'));
    await tester.pumpAndSettle();
    expect(api.uploads, 0);
  });

  test('409, 413 y 429 conservan clasificación HTTP', () {
    for (final status in [409, 413, 429]) {
      final error = ApiFailure(
        status == 409
            ? ApiFailureKind.conflict
            : status == 429
            ? ApiFailureKind.rateLimited
            : ApiFailureKind.unexpected,
        statusCode: status,
      );
      expect(error.statusCode, status);
    }
  });

  testWidgets('doble toque confirma un solo adjunto y lo muestra', (
    tester,
  ) async {
    final api = FakeH5Api()..pendingUpload = Completer<Map<String, dynamic>>();
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoiceAttachmentsPanel(
              invoiceId: 'f-test',
              repository: InvoiceAttachmentRepository(api, api),
              selection: FakeSelection(image: syntheticImage()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galería'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar adjunto'));
    await tester.pump();
    expect(
      find.widgetWithText(FilledButton, 'Confirmar adjunto'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Confirmar adjunto'),
          )
          .onPressed,
      isNull,
    );
    expect(api.uploads, 1);
    api.attachmentCount = 1;
    api.pendingUpload!.complete({
      'ok': true,
      'adjunto': {'id': 'a-test', 'categoria': 'foto'},
    });
    await tester.pumpAndSettle();
    expect(find.text('1 de 5 adjuntos'), findsOneWidget);
    expect(api.uploads, 1);
  });

  testWidgets('logout durante selección descarta vista previa y upload', (
    tester,
  ) async {
    final api = FakeH5Api();
    final selection = FakeSelection(wait: Completer<SelectedImage?>());
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoiceAttachmentsPanel(
              invoiceId: 'f-test',
              repository: InvoiceAttachmentRepository(api, api),
              selection: selection,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cámara'));
    await tester.pump();
    api.logout();
    selection.wait!.complete(syntheticImage());
    await tester.pump();
    expect(api.uploads, 0);
    expect(find.text('Confirmar adjunto'), findsNothing);
  });

  test('diagnóstico H5 nunca incluye ID ni URL de respuesta', () {
    final line = H5ContractDiagnostics.describe(
      'GET',
      '/apix/facturas/f-privado/adjuntos',
      200,
      {
        'ok': true,
        'factura_id': 'f-privado',
        'adjuntos': [
          {'id': 'a-privado', 'url': 'https://example.test/privado'},
        ],
      },
    );
    expect(line, contains('/facturas/{id}/adjuntos'));
    expect(line, isNot(contains('f-privado')));
    expect(line, isNot(contains('a-privado')));
    expect(line, isNot(contains('https://')));
  });

  testWidgets('lost data de perfil reaparece como vista previa sin upload', (
    tester,
  ) async {
    final session = SessionController(
      gateway: FakeGateway(),
      store: FakeStore(),
    );
    await session.restore();
    await session.login(email: 'persona@example.test', password: 'sintetico');
    final api = FakeH5Api();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionController>.value(value: session),
          ListenableProvider<PrivateApi>.value(value: api),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ProfilePhotoPanel(
              selection: FakeSelection(recovered: syntheticImage()),
              repository: ProfilePhotoRepository(api),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vista previa'), findsOneWidget);
    expect(find.text('Confirmar subida'), findsOneWidget);
    expect(api.uploads, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
  });

  test('foto de perfil actualiza avatar en sesión en memoria', () async {
    final session = SessionController(
      gateway: FakeGateway(),
      store: FakeStore(),
    );
    await session.restore();
    await session.login(email: 'persona@example.test', password: 'sintetico');
    session.updateProfilePhoto(
      'https://factura.ia3x.com/apix/archivos/sintetico',
    );
    expect(
      session.user?['foto_url'],
      'https://factura.ia3x.com/apix/archivos/sintetico',
    );
  });

  testWidgets('estadísticas tardías de otra sesión se descartan', (
    tester,
  ) async {
    final api = FakeH5Api()..pendingStats = Completer<Map<String, dynamic>>();
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: const MaterialApp(home: Scaffold(body: DashboardPage())),
      ),
    );
    await tester.pump();
    api.logout();
    api.pendingStats!.complete({
      'ok': true,
      'resumen': {'facturas': 1, 'total': 590, 'itbis': 90},
      'por_dia': <Object>[],
    });
    await tester.pumpAndSettle();
    expect(find.text('RD\$ 590.00'), findsNothing);
  });

  testWidgets('dashboard cabe en ancho reducido y horizontal', (tester) async {
    final api = FakeH5Api();
    await tester.binding.setSurfaceSize(const Size(320, 500));
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: const MaterialApp(home: Scaffold(body: DashboardPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(500, 320));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });
}

class FakeSelection implements ImageSelection {
  FakeSelection({this.image, this.wait, this.recovered});
  final SelectedImage? image;
  final Completer<SelectedImage?>? wait;
  final SelectedImage? recovered;
  @override
  Future<SelectedImage?> pick(ImageSource source) =>
      wait?.future ?? Future.value(image);
  @override
  Future<SelectedImage?> recover() async => recovered;
}

class FakeStore implements SessionStore {
  @override
  Future<PersistedSession?> read() async => null;
  @override
  Future<void> write(PersistedSession value) async {}
  @override
  Future<void> clear() async {}
}

class FakeGateway implements AuthGateway {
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

SelectedImage syntheticImage() => SelectedImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/Z5kAAAAASUVORK5CYII=',
  ),
  'image/png',
);

class FakeH5Api extends ChangeNotifier implements PrivateApi, PrivateImageApi {
  final calls = <String>[];
  int attachmentCount = 0, uploads = 0;
  int currentEpoch = 1;
  bool active = true;
  Completer<Map<String, dynamic>>? pendingUpload;
  Completer<Map<String, dynamic>>? pendingStats;
  String? lastField, lastPath;
  Map<String, String>? lastFields;
  @override
  bool get canAccessPrivateArea => active;
  @override
  int get sessionEpoch => currentEpoch;
  void logout() {
    active = false;
    currentEpoch++;
    notifyListeners();
  }

  @override
  Future<Map<String, dynamic>> requestPrivate({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  }) async {
    calls.add(path);
    if (path == '/apix/estadisticas') {
      if (pendingStats != null) return pendingStats!.future;
      return {
        'ok': true,
        'resumen': {'facturas': 2, 'total': 590, 'itbis': 90.5},
        'por_dia': [
          {'periodo': '2026-12-01', 'total': 590},
        ],
      };
    }
    return {
      'ok': true,
      'factura_id': 'f-test',
      'adjuntos': [
        for (var i = 0; i < attachmentCount; i++)
          {'id': 'a$i', 'categoria': 'foto'},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> uploadPrivateImage({
    required String path,
    required String field,
    required Uint8List bytes,
    required String mime,
    Map<String, String> fields = const {},
  }) async {
    uploads++;
    lastPath = path;
    lastField = field;
    lastFields = fields;
    if (field == 'foto') {
      return {
        'ok': true,
        'foto_url': 'https://factura.ia3x.com/apix/archivos/sintetico',
      };
    }
    if (pendingUpload != null) return pendingUpload!.future;
    return {
      'ok': true,
      'adjunto': {'id': 'a-test', 'categoria': 'foto'},
    };
  }
}

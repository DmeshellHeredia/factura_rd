import 'dart:async';

import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/features/invoices/invoice_history_page.dart';
import 'package:factura_rd/features/invoices/invoice_history_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
    'historial abre factura anterior, estado final y PDF sin POST de emisión',
    (tester) async {
      final api = PageApi();
      final actions = FakeActions();
      await tester.pumpWidget(
        ListenableProvider<PrivateApi>.value(
          value: api,
          child: MaterialApp(
            home: Scaffold(
              body: InvoiceHistoryPage(
                onNew: () {},
                repository: InvoiceHistoryRepository(api, binary: api),
                actions: actions,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('E32 · NCF_SINTETICO'), findsOneWidget);
      await tester.tap(find.textContaining('E32 · NCF_SINTETICO'));
      await tester.pumpAndSettle();
      expect(find.text('Estado final'), findsOneWidget);
      expect(find.textContaining('Motivo:'), findsOneWidget);
      await tester.tap(find.text('Consultar estado DGII'));
      await tester.pumpAndSettle();
      expect(find.text('Estado final'), findsOneWidget);
      await tester.tap(find.text('Abrir PDF'));
      await tester.pumpAndSettle();
      expect(actions.openCount, 1);
      await tester.tap(find.text('Compartir PDF'));
      await tester.pumpAndSettle();
      expect(actions.pdfShareCount, 1);
      await tester.tap(find.text('Compartir enlace temporal'));
      await tester.pumpAndSettle();
      expect(actions.linkShareCount, 1);
      expect(api.calls.where((call) => call == 'POST /apix/facturas'), isEmpty);
    },
  );

  testWidgets('historial descarta información al cambiar sesión', (
    tester,
  ) async {
    final api = PageApi();
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoiceHistoryPage(
              onNew: () {},
              repository: InvoiceHistoryRepository(api, binary: api),
              actions: FakeActions(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('NCF_SINTETICO'), findsWidgets);
    api.invalidate();
    await tester.pump();
    expect(find.textContaining('NCF_SINTETICO'), findsNothing);
  });

  testWidgets('páginas cortas permiten cargar todas las facturas', (
    tester,
  ) async {
    final api = PageApi()..shortPages = true;
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoiceHistoryPage(
              onNew: () {},
              repository: InvoiceHistoryRepository(api, binary: api),
              actions: FakeActions(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 facturas · 1 cargadas'), findsOneWidget);
    await tester.tap(find.text('Cargar más'));
    await tester.pumpAndSettle();
    expect(find.text('3 facturas · 2 cargadas'), findsOneWidget);
    await tester.tap(find.text('Cargar más'));
    await tester.pumpAndSettle();
    expect(find.text('3 facturas · 3 cargadas'), findsOneWidget);
  });

  testWidgets('mapa usa la ubicación registrada y muestra atribución', (
    tester,
  ) async {
    final api = PageApi()..withLocation = true;
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoiceHistoryPage(
              onNew: () {},
              repository: InvoiceHistoryRepository(api, binary: api),
              actions: FakeActions(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mapa de facturas'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
    expect(api.calls.where((call) => call == 'GET /apix/facturas').length, 2);
  });

  testWidgets('429 informa espera sin perder la pantalla', (tester) async {
    final api = PageApi()..rateLimit = true;
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoiceHistoryPage(
              onNew: () {},
              repository: InvoiceHistoryRepository(api, binary: api),
              actions: FakeActions(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Demasiadas consultas'), findsOneWidget);
    expect(find.text('Historial de facturas'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Actualizar'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('doble toque crea un solo enlace y muestra carga', (
    tester,
  ) async {
    final api = PageApi()..shareGate = Completer<Map<String, dynamic>>();
    final actions = FakeActions();
    await mountHistory(tester, api, actions);
    await openDetail(tester);
    final button = find.text('Compartir enlace temporal');
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(api.sharePosts, 1);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    api.shareGate!.complete(validLink());
    await tester.pumpAndSettle();
    expect(actions.linkShareCount, 1);
  });

  testWidgets(
    'HTTP aceptado ilegible bloquea reenvío y explica incertidumbre',
    (tester) async {
      final api = PageApi()..shareResponse = {'ok': true};
      await mountHistory(tester, api, FakeActions());
      await openDetail(tester);
      await tester.tap(find.text('Compartir enlace temporal'));
      await tester.pumpAndSettle();
      expect(find.textContaining('pudo haberse creado'), findsOneWidget);
      expect(api.sharePosts, 1);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(
                OutlinedButton,
                'Enlace pendiente de verificación',
              ),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets('URL inválida no se comparte ni se repite el POST', (
    tester,
  ) async {
    final api = PageApi()
      ..shareResponse = {
        ...validLink(),
        'url': 'https://ejemplo.invalid/apix/archivos/token-sintetico',
      };
    final actions = FakeActions();
    await mountHistory(tester, api, actions);
    await openDetail(tester);
    await tester.tap(find.text('Compartir enlace temporal'));
    await tester.pumpAndSettle();
    expect(find.textContaining('pudo haberse creado'), findsOneWidget);
    expect(actions.linkShareCount, 0);
    expect(api.sharePosts, 1);
  });

  testWidgets('fallo de share_plus reutiliza enlace sin otro POST', (
    tester,
  ) async {
    final api = PageApi();
    final actions = FakeActions()..failLinkOnce = true;
    await mountHistory(tester, api, actions);
    await openDetail(tester);
    await tester.tap(find.text('Compartir enlace temporal'));
    await tester.pumpAndSettle();
    expect(find.textContaining('se creó'), findsOneWidget);
    expect(api.sharePosts, 1);
    await tester.tap(find.text('Abrir hoja de compartir otra vez'));
    await tester.pumpAndSettle();
    expect(api.sharePosts, 1);
    expect(actions.linkShareCount, 2);
  });

  testWidgets(
    'consulta final manual sin cambio muestra feedback y no hace polling',
    (tester) async {
      final api = PageApi()..statusGate = Completer<Map<String, dynamic>>();
      await mountHistory(tester, api, FakeActions());
      await openDetail(tester);
      await tester.tap(find.text('Consultar estado DGII'));
      await tester.pump();
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Consultar estado DGII'),
            )
            .onPressed,
        isNull,
      );
      api.statusGate!.complete(finalStatus());
      await tester.pumpAndSettle();
      expect(
        find.text('Consulta completada. El estado continúa rechazado.'),
        findsOneWidget,
      );
      expect(api.calls.where((call) => call.endsWith('/estado')).length, 1);
    },
  );

  testWidgets('E32 identifica consumidor final en detalle', (tester) async {
    await mountHistory(tester, PageApi(), FakeActions());
    await openDetail(tester);
    expect(find.text('Receptor: Consumidor final'), findsOneWidget);
  });

  testWidgets(
    'detalle conserva e-NCF y líneas en ancho reducido y horizontal',
    (tester) async {
      final api = PageApi();
      await tester.binding.setSurfaceSize(const Size(320, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await mountHistory(tester, api, FakeActions());
      await openDetail(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).maxLines,
        1,
      );
      expect(find.text('Cantidad'), findsOneWidget);
      expect(find.text('Precio'), findsOneWidget);
      expect(find.text('Descuento'), findsOneWidget);
      expect(find.text('ITBIS'), findsOneWidget);
      expect(find.text('Total línea'), findsOneWidget);
      await tester.binding.setSurfaceSize(const Size(600, 320));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('logout durante POST descarta enlace de sesión anterior', (
    tester,
  ) async {
    final api = PageApi()..shareGate = Completer<Map<String, dynamic>>();
    final actions = FakeActions();
    await mountHistory(tester, api, actions);
    await openDetail(tester);
    await tester.tap(find.text('Compartir enlace temporal'));
    await tester.pump();
    api.invalidate();
    api.shareGate!.complete(validLink());
    await tester.pumpAndSettle();
    expect(actions.linkShareCount, 0);
    expect(find.textContaining('token-sintetico'), findsNothing);
  });
}

Future<void> mountHistory(
  WidgetTester tester,
  PageApi api,
  FakeActions actions,
) async {
  await tester.pumpWidget(
    ListenableProvider<PrivateApi>.value(
      value: api,
      child: MaterialApp(
        home: Scaffold(
          body: InvoiceHistoryPage(
            onNew: () {},
            repository: InvoiceHistoryRepository(api, binary: api),
            actions: actions,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openDetail(WidgetTester tester) async {
  await tester.tap(find.textContaining('E32 · NCF_SINTETICO'));
  await tester.pumpAndSettle();
}

Map<String, dynamic> validLink() => {
  'ok': true,
  'url': 'https://factura.ia3x.com/apix/archivos/token-sintetico',
  'expira': '2026-12-07T12:00:00Z',
};

Map<String, dynamic> finalStatus() => {
  'ok': true,
  'ncf': 'NCF_SINTETICO',
  'estado_dgii': 'rechazado',
  'nombre_estado': 'Rechazado',
  'cambio': false,
  'es_final': true,
  'mensaje_dgii': 'Motivo sintético',
};

class PageApi extends ChangeNotifier implements PrivateApi, PrivateBinaryApi {
  final calls = <String>[];
  bool shortPages = false;
  bool withLocation = false;
  bool rateLimit = false;
  int sharePosts = 0;
  Map<String, dynamic>? shareResponse;
  Completer<Map<String, dynamic>>? shareGate;
  Completer<Map<String, dynamic>>? statusGate;
  bool access = true;
  int epoch = 1;
  void invalidate() {
    access = false;
    epoch++;
    notifyListeners();
  }

  @override
  bool get canAccessPrivateArea => access;
  @override
  int get sessionEpoch => epoch;
  @override
  Future<Map<String, dynamic>> requestPrivate({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  }) async {
    calls.add('$method $path');
    if (path == '/apix/facturas' && method == 'GET') {
      if (rateLimit) {
        throw const ApiFailure(
          ApiFailureKind.rateLimited,
          retryAfter: Duration(minutes: 1),
        );
      }
      if (shortPages) {
        final page = query?['pagina'] as int;
        return {
          'ok': true,
          'total': 3,
          'pagina': page,
          'facturas': [
            {...record(), 'id': 'f$page', 'ncf': 'NCF_$page'},
          ],
        };
      }
      return {
        'ok': true,
        'total': 1,
        'pagina': 1,
        'facturas': [record(withLocation: withLocation)],
      };
    }
    if (path == '/apix/facturas/f1' && method == 'GET') {
      return {'ok': true, 'factura': record(withLocation: withLocation)};
    }
    if (path.endsWith('/estado')) {
      if (statusGate != null) return statusGate!.future;
      return {
        'ok': true,
        'ncf': 'NCF_SINTETICO',
        'estado_dgii': 'rechazado',
        'nombre_estado': 'Rechazado',
        'cambio': false,
        'es_final': true,
        'mensaje_dgii': 'Motivo sintético',
      };
    }
    if (path.endsWith('/compartir')) {
      sharePosts++;
      if (shareGate != null) return shareGate!.future;
      return shareResponse ?? validLink();
    }
    throw StateError('Ruta no esperada');
  }

  @override
  Future<Uint8List> requestPrivateBytes(String path) async {
    calls.add('GET $path');
    return Uint8List.fromList('%PDF-1.4\nmock\n%%EOF'.codeUnits);
  }
}

Map<String, dynamic> record({bool withLocation = false}) => {
  'id': 'f1',
  'tipo_ecf': '32',
  'ncf': 'NCF_SINTETICO',
  'fecha_emision': '2026-12-06',
  'total': 590,
  'estado_dgii': 'rechazado',
  'mensaje_dgii': 'Motivo sintético',
  'receptor': {'razon_social': 'Receptor sintético'},
  if (withLocation) 'ubicacion': {'latitud': 18.48, 'longitud': -69.93},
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

class FakeActions implements HistoryExternalActions {
  int openCount = 0, pdfShareCount = 0, linkShareCount = 0;
  bool failLinkOnce = false;
  @override
  Future<bool> openPdf(Uint8List bytes) async {
    openCount++;
    return true;
  }

  @override
  Future<void> sharePdf(Uint8List bytes) async {
    pdfShareCount++;
  }

  @override
  Future<void> shareLink(String url) async {
    linkShareCount++;
    if (failLinkOnce) {
      failLinkOnce = false;
      throw StateError('simulado');
    }
  }
}

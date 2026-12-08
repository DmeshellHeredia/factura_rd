import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/invoices/invoice_location.dart';
import 'package:factura_rd/features/invoices/invoice_models.dart';
import 'package:factura_rd/features/invoices/invoice_page.dart';
import 'package:factura_rd/features/invoices/uncertain_emission_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('selección paginada, cálculo visible e invalidación al editar', (
    tester,
  ) async {
    final api = InvoiceUiApi();
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoicePage(
              ownerId: 'test-user',
              visible: true,
              onClients: () {},
              onProducts: () {},
              location: FixedLocation(),
              pendingStore: MemoryPending(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Agregar producto'));
    await tester.pumpAndSettle();
    expect(find.text('Producto de prueba'), findsOneWidget);
    await tester.tap(find.text('Producto de prueba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calcular con el servidor'));
    await tester.pumpAndSettle();
    expect(find.text('Total: RD\$ 118.0'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Revisar y emitir'), 180);
    expect(find.text('Revisar y emitir'), findsOneWidget);
    await tester.tap(find.byTooltip('Editar línea'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Cantidad'), '2.5');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Total: RD\$ 118.0'), findsNothing);
    expect(api.issueCount, 0);
  });

  testWidgets(
    'confirmación cancelada no transmite y formulario cabe con teclado',
    (tester) async {
      tester.view.physicalSize = const Size(420, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = InvoiceUiApi();
      await tester.pumpWidget(
        ListenableProvider<PrivateApi>.value(
          value: api,
          child: MaterialApp(
            home: Scaffold(
              body: InvoicePage(
                ownerId: 'test-user',
                visible: true,
                onClients: () {},
                onProducts: () {},
                location: FixedLocation(),
                pendingStore: MemoryPending(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Agregar producto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Producto de prueba'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calcular con el servidor'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Revisar y emitir'), 180);
      await tester.tap(find.text('Revisar y emitir'));
      await tester.pumpAndSettle();
      expect(find.text('Confirmar emisión electrónica'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(api.issueCount, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tipo 31 exige cliente y muestra resultado tras confirmar', (
    tester,
  ) async {
    final api = InvoiceUiApi();
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoicePage(
              ownerId: 'test-user',
              visible: true,
              onClients: () {},
              onProducts: () {},
              location: FixedLocation(),
              pendingStore: MemoryPending(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('32 · Consumo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('31 · Crédito fiscal').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar cliente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cliente de prueba').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar producto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Producto de prueba').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calcular con el servidor'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Revisar y emitir'), 180);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revisar y emitir'));
    await tester.pumpAndSettle();
    expect(api.issueCount, 0);
    await tester.tap(find.text('Emitir una vez'));
    await tester.pump();
    await tester.pump();
    expect(api.issueCount, 1);
    expect(find.textContaining('NCF: NCF_TEST'), findsOneWidget);
  });
  testWidgets('selector privado se cierra al invalidarse la sesión', (
    tester,
  ) async {
    final api = InvoiceUiApi();
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoicePage(
              ownerId: 'test-user',
              visible: true,
              onClients: () {},
              onProducts: () {},
              location: FixedLocation(),
              pendingStore: MemoryPending(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Agregar producto'));
    await tester.pumpAndSettle();
    expect(find.text('Seleccionar producto activo'), findsOneWidget);
    api.invalidate();
    await tester.pumpAndSettle();
    expect(find.text('Seleccionar producto activo'), findsNothing);
    expect(find.text('Producto de prueba'), findsNothing);
  });

  testWidgets('rechazo DGII final muestra motivo sanitizado sin error de red', (
    tester,
  ) async {
    final api = InvoiceUiApi()
      ..statusAnswer = {
        'ok': true,
        'ncf': 'NCF_SINTETICO',
        'estado_dgii': 'rechazado',
        'nombre_estado': 'Rechazado',
        'cambio': true,
        'es_final': true,
        'mensaje_dgii': 'RNC: 123456789 no válido para E32',
      };
    await tester.pumpWidget(
      ListenableProvider<PrivateApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: InvoicePage(
              ownerId: 'test-user',
              visible: true,
              onClients: () {},
              onProducts: () {},
              location: FixedLocation(),
              pendingStore: MemoryPending(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Agregar producto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Producto de prueba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calcular con el servidor'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Revisar y emitir'), 180);
    await tester.tap(find.text('Revisar y emitir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Emitir una vez'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Rechazada por DGII (estado final)'), findsOneWidget);
    expect(find.textContaining('Motivo DGII:'), findsOneWidget);
    expect(find.textContaining('123456789'), findsNothing);
    expect(find.text('Seguimiento pendiente'), findsNothing);
    expect(find.textContaining('Revisa la conexión'), findsNothing);
    expect(api.issueCount, 1);
  });
}

class InvoiceUiApi extends ChangeNotifier implements PrivateApi {
  int issueCount = 0;
  Map<String, dynamic>? statusAnswer;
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
    if (path.endsWith('/estado') && statusAnswer != null) return statusAnswer!;
    if (path == '/apix/productos') {
      return {
        'ok': true,
        'total': 1,
        'pagina': 1,
        'por_pagina': 20,
        'categorias': [],
        'productos': [
          {
            'id': 'p1',
            'nombre': 'Producto de prueba',
            'precio': 100,
            'tasa_itbis': 18,
            'unidad_medida': 47,
            'bien_servicio': 1,
            'activo': true,
          },
        ],
      };
    }
    if (path == '/apix/clientes') {
      return {
        'ok': true,
        'total': 1,
        'pagina': 1,
        'por_pagina': 20,
        'clientes': [
          {'id': 'c1', 'nombre': 'Cliente de prueba', 'rnc': '123456789'},
        ],
      };
    }
    if (path == '/apix/facturas/calcular') {
      return {
        'ok': true,
        'calculo': {
          'tipo_ecf': data?['tipo_ecf'],
          'items': [
            {
              'descripcion': 'Ejemplo sintético',
              'cantidad': 1,
              'precio_unitario': 100,
              'descuento': 0,
              'tasa_itbis': 18,
              'subtotal': 100,
              'itbis': 18,
            },
          ],
          'cantidad_items': 1,
          'descuentos': 0,
          'gravado_18': 100,
          'gravado_16': 0,
          'exento': 0,
          'subtotal': 100,
          'itbis_18': 18,
          'itbis_16': 0,
          'total_itbis': 18,
          'total': 118,
          'envio_dgii': 'RFCE',
          'valida_para_emitir': true,
          'avisos': [],
        },
      };
    }
    if (path == '/apix/facturas') {
      issueCount++;
      return {
        'ok': true,
        'factura': {
          'id': 'f1',
          'uid': data!['uid'],
          'tipo_ecf': data['tipo_ecf'],
          'ncf': 'NCF_TEST',
          'total': 118,
          'estado_dgii': 'enviado',
        },
      };
    }
    throw StateError('Ruta inesperada');
  }
}

class FixedLocation implements InvoiceLocation {
  @override
  Future<GeoPoint> current() async => const GeoPoint(18.5, -69.9);
}

class MemoryPending implements UncertainEmissionStore {
  String? uid;
  @override
  Future<PendingEmissionState> read(String ownerId) async =>
      PendingEmissionState(uid: uid);
  @override
  Future<void> write(String ownerId, String value) async {
    uid = value;
  }

  @override
  Future<void> clear(String ownerId, String value) async {
    uid = null;
  }
}

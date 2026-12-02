import 'dart:async';

import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/features/home/h2_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
    'clientes: vacío, búsqueda, paginación y cancelación de eliminación',
    (tester) async {
      final api = UiApi()
        ..expected.addAll(List.filled(3, 'GET /apix/clientes'))
        ..answers.addAll([
          clientList([], total: 0),
          clientList([
            {'id': 'c1', 'nombre': 'Cliente A', 'rnc': '000000001'},
          ], total: 21),
          clientList(
            [
              {'id': 'c2', 'nombre': 'Cliente B', 'rnc': '000000002'},
            ],
            page: 2,
            total: 21,
          ),
        ]);
      await tester.pumpWidget(wrap(api, const ClientsPage()));
      await tester.pumpAndSettle();
      expect(find.text('Todavía no hay clientes.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Cliente');
      await tester.tap(find.byTooltip('Buscar'));
      await tester.pumpAndSettle();
      expect(find.text('Cliente A'), findsOneWidget);
      expect(api.calls[1].query, {
        'q': 'Cliente',
        'pagina': 1,
        'por_pagina': 20,
      });
      await tester.tap(find.byTooltip('Página siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Cliente B'), findsOneWidget);
      await tester.tap(find.byTooltip('Eliminar Cliente B'));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar Cliente B?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(api.calls.where((e) => e.method == 'DELETE'), isEmpty);
    },
  );

  testWidgets(
    'clientes: formulario consulta RNC sin sobrescribir nombre y guarda una vez',
    (tester) async {
      final api = UiApi()
        ..expected.addAll([
          'GET /apix/clientes',
          'GET /apix/catalogos/provincias',
          'GET /apix/rnc/000000001',
          'POST /apix/clientes',
          'GET /apix/clientes',
        ])
        ..answers.addAll([
          clientList([], total: 0),
          catalog('provincias', []),
          {
            'ok': true,
            'contribuyente': {
              'rnc': '000000001',
              'nombre': 'Nombre oficial',
              'nombre_comercial': 'Marca',
              'facturador_electronico': null,
            },
          },
          {
            'ok': true,
            'cliente': {
              'id': 'c1',
              'nombre': 'Nombre propio',
              'rnc': '000000001',
            },
          },
          clientList([
            {'id': 'c1', 'nombre': 'Nombre propio', 'rnc': '000000001'},
          ], total: 1),
        ]);
      await tester.pumpWidget(wrap(api, const ClientsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre *'),
        'Nombre propio',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'RNC'),
        '000000001',
      );
      await tester.tap(find.text('Consultar RNC'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Completar'));
      await tester.pumpAndSettle();
      expect(find.text('Nombre propio'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Guardar cliente'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ClientFormPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Guardar cliente'));
      await tester.pumpAndSettle();
      expect(api.calls.where((e) => e.method == 'POST').length, 1);
      expect(
        api.calls.firstWhere((e) => e.method == 'POST').data?['nombre'],
        'Nombre propio',
      );
      expect(find.text('Nombre propio'), findsOneWidget);
    },
  );

  testWidgets('productos: catálogos oficiales, decimal y confirmación', (
    tester,
  ) async {
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/productos',
        'GET /apix/catalogos/tasas_itbis',
        'GET /apix/catalogos/unidades_medida',
        'GET /apix/catalogos/bien_servicio',
        'POST /apix/productos',
        'GET /apix/productos',
      ])
      ..answers.addAll([
        productList([]),
        catalog('tasas_itbis', [
          {'codigo': '18', 'nombre': '18%'},
        ]),
        catalog('unidades_medida', [
          {'codigo': '47', 'nombre': 'Unidad'},
        ]),
        catalog('bien_servicio', [
          {'codigo': '1', 'nombre': 'Bien'},
        ]),
        {
          'ok': true,
          'producto': {'id': 'p1', 'nombre': 'Artículo', 'precio': 12.75},
        },
        productList([
          {
            'id': 'p1',
            'nombre': 'Artículo',
            'precio': 12.75,
            'tasa_itbis': 18,
            'activo': true,
          },
        ]),
      ]);
    await tester.pumpWidget(wrap(api, const ProductsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre *'),
      'Artículo',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio sin ITBIS *'),
      '12.75',
    );
    tester.testTextInput.hide();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Guardar producto'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ProductFormPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -150));
    await tester.pump();
    await tester.tap(find.text('Guardar producto'));
    await tester.pumpAndSettle();
    expect(
      api.calls.firstWhere((e) => e.method == 'POST').data?['precio'],
      12.75,
    );
    expect(
      api.calls.firstWhere((e) => e.method == 'POST').data?['unidad_medida'],
      47,
    );
    expect(find.text('Artículo'), findsOneWidget);
  });

  testWidgets(
    'cliente: fallo de eliminación conserva registro y éxito actualiza lista',
    (tester) async {
      final api = UiApi()
        ..expected.addAll([
          'GET /apix/clientes',
          'DELETE /apix/clientes/c1',
          'DELETE /apix/clientes/c1',
          'GET /apix/clientes',
        ])
        ..answers.addAll([
          clientList([
            {'id': 'c1', 'nombre': 'Desechable'},
          ]),
          const ApiFailure(ApiFailureKind.conflict),
          {'ok': true},
          clientList([], total: 0),
        ]);
      await tester.pumpWidget(wrap(api, const ClientsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Eliminar Desechable'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('Desechable'), findsOneWidget);
      expect(find.textContaining('conflicto'), findsOneWidget);
      await tester.tap(find.byTooltip('Eliminar Desechable'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('Todavía no hay clientes.'), findsOneWidget);
      expect(api.calls.where((e) => e.method == 'DELETE').length, 2);
    },
  );

  testWidgets(
    'producto: timeout de creación mantiene formulario y resultado incierto',
    (tester) async {
      final api = UiApi()
        ..expected.addAll([
          'GET /apix/productos',
          'GET /apix/catalogos/tasas_itbis',
          'GET /apix/catalogos/unidades_medida',
          'GET /apix/catalogos/bien_servicio',
          'POST /apix/productos',
        ])
        ..answers.addAll([
          productList([]),
          catalog('tasas_itbis', [
            {'codigo': '18', 'nombre': '18%'},
          ]),
          catalog('unidades_medida', [
            {'codigo': '47', 'nombre': 'Unidad'},
          ]),
          catalog('bien_servicio', [
            {'codigo': '1', 'nombre': 'Bien'},
          ]),
          const ApiFailure(ApiFailureKind.timeout),
        ]);
      await tester.pumpWidget(wrap(api, const ProductsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre *'),
        'Artículo',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Precio sin ITBIS *'),
        '12.75',
      );
      tester.testTextInput.hide();
      await tester.scrollUntilVisible(
        find.text('Guardar producto'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ProductFormPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.drag(find.byType(ListView).last, const Offset(0, -150));
      await tester.pump();
      await tester.tap(find.text('Guardar producto'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No se pudo confirmar si el cambio'),
        findsOneWidget,
      );
      expect(find.byType(ProductFormPage), findsOneWidget);
      expect(api.calls.where((e) => e.method == 'POST').length, 1);
    },
  );

  testWidgets('edición tardía no abre datos de una sesión anterior', (
    tester,
  ) async {
    final detail = Completer<Map<String, dynamic>>();
    final api = UiApi()
      ..expected.addAll(['GET /apix/clientes', 'GET /apix/clientes/c1'])
      ..answers.addAll([
        clientList([
          {'id': 'c1', 'nombre': 'Anterior'},
        ]),
        detail.future,
      ]);
    await tester.pumpWidget(wrap(api, const ClientsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar Anterior'));
    await tester.pump();
    api.epoch = 2;
    api.notifyListeners();
    detail.complete({
      'ok': true,
      'cliente': {'id': 'c1', 'nombre': 'Anterior'},
    });
    await tester.pumpAndSettle();
    expect(find.byType(ClientFormPage), findsNothing);
    expect(find.text('Anterior'), findsNothing);
  });

  testWidgets('producto: edición y eliminación confirmadas actualizan lista', (
    tester,
  ) async {
    final original = {
      'id': 'p1',
      'nombre': 'Original',
      'precio': 12.75,
      'tasa_itbis': 18,
      'unidad_medida': 47,
      'bien_servicio': 1,
      'activo': true,
    };
    final updated = {...original, 'nombre': 'Editado'};
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/productos',
        'GET /apix/productos/p1',
        'GET /apix/catalogos/tasas_itbis',
        'GET /apix/catalogos/unidades_medida',
        'GET /apix/catalogos/bien_servicio',
        'PUT /apix/productos/p1',
        'GET /apix/productos',
        'DELETE /apix/productos/p1',
        'GET /apix/productos',
      ])
      ..answers.addAll([
        productList([original]),
        {'ok': true, 'producto': original},
        catalog('tasas_itbis', [
          {'codigo': '18', 'nombre': '18%'},
        ]),
        catalog('unidades_medida', [
          {'codigo': '47', 'nombre': 'Unidad'},
        ]),
        catalog('bien_servicio', [
          {'codigo': '1', 'nombre': 'Bien'},
        ]),
        {'ok': true},
        productList([updated]),
        {'ok': true},
        productList([]),
      ]);
    await tester.pumpWidget(wrap(api, const ProductsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar Original'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre *'),
      'Editado',
    );
    tester.testTextInput.hide();
    await tester.scrollUntilVisible(
      find.text('Guardar producto'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ProductFormPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -150));
    await tester.pump();
    await tester.tap(find.text('Guardar producto'));
    await tester.pumpAndSettle();
    expect(
      api.calls.firstWhere((e) => e.method == 'PUT').data?['nombre'],
      'Editado',
    );
    expect(find.text('Editado'), findsOneWidget);
    await tester.tap(find.byTooltip('Eliminar Editado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no hay productos.'), findsOneWidget);
  });

  testWidgets('cliente: error 422 de edición conserva formulario', (
    tester,
  ) async {
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/clientes',
        'GET /apix/clientes/c1',
        'GET /apix/catalogos/provincias',
        'PUT /apix/clientes/c1',
      ])
      ..answers.addAll([
        clientList([
          {'id': 'c1', 'nombre': 'Original'},
        ]),
        {
          'ok': true,
          'cliente': {'id': 'c1', 'nombre': 'Original'},
        },
        catalog('provincias', []),
        const ApiFailure(ApiFailureKind.validation),
      ]);
    await tester.pumpWidget(wrap(api, const ClientsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar Original'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Guardar cliente'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ClientFormPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Guardar cliente'));
    await tester.pumpAndSettle();
    expect(find.byType(ClientFormPage), findsOneWidget);
    expect(find.text('Revisa los datos ingresados.'), findsOneWidget);
    expect(api.calls.where((e) => e.method == 'PUT').length, 1);
  });

  testWidgets(
    'RNC: 404 y 429 conservan formulario y bloquean consulta inmediata',
    (tester) async {
      final api = UiApi()
        ..expected.addAll([
          'GET /apix/clientes',
          'GET /apix/catalogos/provincias',
          'GET /apix/rnc/000000001',
          'GET /apix/rnc/000000001',
        ])
        ..answers.addAll([
          clientList([], total: 0),
          catalog('provincias', []),
          const ApiFailure(ApiFailureKind.notFound),
          const ApiFailure(
            ApiFailureKind.rateLimited,
            retryAfter: Duration(minutes: 1),
          ),
        ]);
      await tester.pumpWidget(wrap(api, const ClientsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'RNC'),
        '000000001',
      );
      tester.testTextInput.hide();
      await tester.tap(find.text('Consultar RNC'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('No se encontró ese RNC.'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ClientFormPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('No se encontró ese RNC.'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Consultar RNC'),
        -300,
        scrollable: find
            .descendant(
              of: find.byType(ClientFormPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Consultar RNC'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Límite de solicitudes'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ClientFormPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.textContaining('Límite de solicitudes'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Consultar RNC'),
        -300,
        scrollable: find
            .descendant(
              of: find.byType(ClientFormPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Consultar RNC'));
      await tester.pump();
      expect(api.calls.where((e) => e.path.startsWith('/apix/rnc/')).length, 2);
      expect(find.byType(ClientFormPage), findsOneWidget);
    },
  );

  testWidgets('cliente: envío pendiente deshabilita segundo POST', (
    tester,
  ) async {
    final pending = Completer<Map<String, dynamic>>();
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/clientes',
        'GET /apix/catalogos/provincias',
        'POST /apix/clientes',
        'GET /apix/clientes',
      ])
      ..answers.addAll([
        clientList([], total: 0),
        catalog('provincias', []),
        pending.future,
        clientList([
          {'id': 'c1', 'nombre': 'Único'},
        ]),
      ]);
    await tester.pumpWidget(wrap(api, const ClientsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre *'),
      'Único',
    );
    tester.testTextInput.hide();
    await tester.scrollUntilVisible(
      find.text('Guardar cliente'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ClientFormPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -150));
    await tester.pump();
    await tester.tap(find.text('Guardar cliente'));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Guardar cliente'),
          )
          .onPressed,
      isNull,
    );
    expect(api.calls.where((e) => e.method == 'POST').length, 1);
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pump();
    expect(find.byType(ClientFormPage), findsOneWidget);
    pending.complete({
      'ok': true,
      'cliente': {'id': 'c1', 'nombre': 'Único'},
    });
    await tester.pump();
    expect(find.text('Cliente guardado correctamente.'), findsOneWidget);
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pump();
    expect(find.byType(ClientFormPage), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Único'), findsOneWidget);
    expect(api.calls.where((e) => e.method == 'POST').length, 1);
  });

  testWidgets('producto: predeterminados oficiales independientes del orden', (
    tester,
  ) async {
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/productos',
        'GET /apix/catalogos/tasas_itbis',
        'GET /apix/catalogos/unidades_medida',
        'GET /apix/catalogos/bien_servicio',
        'POST /apix/productos',
        'GET /apix/productos',
      ])
      ..answers.addAll([
        productList([]),
        catalog('tasas_itbis', [
          {'codigo': 0, 'nombre': 'Exento'},
          {'codigo': 16, 'nombre': '16%'},
          {'codigo': 18, 'nombre': '18%'},
        ]),
        catalog(
          'unidades_medida',
          List.generate(
            48,
            (index) => {
              'codigo': 48 - index,
              'nombre': index == 1 ? 'Unidad' : 'Medida ${48 - index}',
            },
          ),
        ),
        catalog('bien_servicio', [
          {'codigo': 2, 'nombre': 'Servicio'},
          {'codigo': 1, 'nombre': 'Bien'},
        ]),
        {
          'ok': true,
          'producto': {'id': 'p1', 'nombre': 'Artículo', 'precio': 1.25},
        },
        productList([
          {'id': 'p1', 'nombre': 'Artículo', 'precio': 1.25},
        ]),
      ]);
    await tester.pumpWidget(wrap(api, const ProductsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    final options = tester
        .widgetList<DropdownButton<String>>(find.byType(DropdownButton<String>))
        .map((dropdown) => dropdown.items?.length)
        .toList();
    expect(options, containsAll([3, 48, 2]));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre *'),
      'Artículo',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio sin ITBIS *'),
      '1.25',
    );
    tester.testTextInput.hide();
    await tester.scrollUntilVisible(
      find.text('Guardar producto'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ProductFormPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -150));
    await tester.pump();
    await tester.tap(find.text('Guardar producto'));
    await tester.pumpAndSettle();
    final payload = api.calls.firstWhere((e) => e.method == 'POST').data!;
    expect(payload['tasa_itbis'], 18);
    expect(payload['unidad_medida'], 47);
    expect(payload['bien_servicio'], 1);
    expect(payload.containsKey('codigo'), isFalse);
  });

  testWidgets('producto: sin predeterminados exige elección', (tester) async {
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/productos',
        'GET /apix/catalogos/tasas_itbis',
        'GET /apix/catalogos/unidades_medida',
        'GET /apix/catalogos/bien_servicio',
      ])
      ..answers.addAll([
        productList([]),
        catalog('tasas_itbis', [
          {'codigo': '0', 'nombre': 'Exento'},
          {'codigo': '16', 'nombre': '16%'},
        ]),
        catalog('unidades_medida', [
          {'codigo': '48', 'nombre': 'Caja'},
        ]),
        catalog('bien_servicio', [
          {'codigo': '2', 'nombre': 'Servicio'},
        ]),
      ]);
    await tester.pumpWidget(wrap(api, const ProductsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre *'),
      'Artículo',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio sin ITBIS *'),
      '1.25',
    );
    tester.testTextInput.hide();
    await tester.scrollUntilVisible(
      find.text('Guardar producto'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ProductFormPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -150));
    await tester.pump();
    await tester.tap(find.text('Guardar producto'));
    await tester.pumpAndSettle();
    expect(api.calls.where((e) => e.method == 'POST'), isEmpty);
  });

  testWidgets('producto: indicadores incompatibles no se envían', (
    tester,
  ) async {
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/productos',
        'GET /apix/catalogos/tasas_itbis',
        'GET /apix/catalogos/unidades_medida',
        'GET /apix/catalogos/bien_servicio',
      ])
      ..answers.addAll([
        productList([]),
        catalog('tasas_itbis', [
          {'codigo': '1', 'nombre': 'Indicador 18%'},
        ]),
        catalog('unidades_medida', [
          {'codigo': 'X', 'nombre': 'Desconocida'},
        ]),
        catalog('bien_servicio', [
          {'codigo': '3', 'nombre': 'Otro'},
        ]),
      ]);
    await tester.pumpWidget(wrap(api, const ProductsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Guardar producto'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ProductFormPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Guardar producto'),
          )
          .onPressed,
      isNull,
    );
    expect(api.calls.where((e) => e.method == 'POST'), isEmpty);
  });

  testWidgets('cliente: 429 bloquea acciones del listado y muestra espera', (
    tester,
  ) async {
    final api = UiApi()
      ..expected.add('GET /apix/clientes')
      ..answers.add(
        const ApiFailure(
          ApiFailureKind.rateLimited,
          retryAfter: Duration(minutes: 1),
        ),
      );
    await tester.pumpWidget(wrap(api, const ClientsPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Límite de solicitudes'), findsOneWidget);
    expect(find.text('Todavía no hay clientes.'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Nuevo'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.search))
          .onPressed,
      isNull,
    );
    expect(api.calls, hasLength(1));
  });

  testWidgets('cliente: 404 de detalle actualiza el listado', (tester) async {
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/clientes',
        'GET /apix/clientes/c1',
        'GET /apix/clientes',
      ])
      ..answers.addAll([
        clientList([
          {'id': 'c1', 'nombre': 'Antiguo'},
        ]),
        const ApiFailure(ApiFailureKind.notFound),
        clientList([], total: 0),
      ]);
    await tester.pumpWidget(wrap(api, const ClientsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar Antiguo'));
    await tester.pumpAndSettle();
    expect(find.text('Antiguo'), findsNothing);
    expect(find.textContaining('ya no está disponible'), findsOneWidget);
    expect(api.calls, hasLength(3));
  });

  testWidgets('cliente: diálogo privado se cierra al terminar sesión', (
    tester,
  ) async {
    final api = UiApi()
      ..expected.add('GET /apix/clientes')
      ..answers.add(
        clientList([
          {'id': 'c1', 'nombre': 'Privado'},
        ]),
      );
    await tester.pumpWidget(wrap(api, const ClientsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar Privado'));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar Privado?'), findsOneWidget);
    api.allow = false;
    api.epoch++;
    api.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('¿Eliminar Privado?'), findsNothing);
    expect(find.text('Privado'), findsNothing);
  });

  testWidgets(
    'cliente: cambio de RNC consultado exige confirmar antes de guardar',
    (tester) async {
      final api = UiApi()
        ..expected.addAll([
          'GET /apix/clientes',
          'GET /apix/catalogos/provincias',
          'GET /apix/rnc/000000001',
          'POST /apix/clientes',
          'GET /apix/clientes',
        ])
        ..answers.addAll([
          clientList([], total: 0),
          catalog('provincias', []),
          {
            'ok': true,
            'contribuyente': {
              'rnc': '000000001',
              'nombre': 'Nombre consultado',
              'nombre_comercial': 'Marca consultada',
              'estado': 'Activo',
            },
          },
          {
            'ok': true,
            'cliente': {'id': 'c1', 'nombre': 'Nombre consultado'},
          },
          clientList([
            {'id': 'c1', 'nombre': 'Nombre consultado'},
          ]),
        ]);
      await tester.pumpWidget(wrap(api, const ClientsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'RNC'),
        '000000001',
      );
      await tester.tap(find.text('Consultar RNC'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Estado: Activo'), findsOneWidget);
      await tester.tap(find.text('Completar'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'RNC'),
        '000000002',
      );
      final scrollable = find
          .descendant(
            of: find.byType(ClientFormPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('El RNC cambió. Revisé los datos autocompletados.'),
        200,
        scrollable: scrollable,
      );
      expect(
        find.text('El RNC cambió. Revisé los datos autocompletados.'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Guardar cliente'),
        300,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Guardar cliente'));
      await tester.pump();
      expect(
        find.textContaining('El RNC cambió después de la consulta'),
        findsOneWidget,
      );
      expect(api.calls.where((e) => e.method == 'POST'), isEmpty);
      await tester.scrollUntilVisible(
        find.text('El RNC cambió. Revisé los datos autocompletados.'),
        -300,
        scrollable: scrollable,
      );
      await tester.tap(
        find.text('El RNC cambió. Revisé los datos autocompletados.'),
      );
      await tester.scrollUntilVisible(
        find.text('Guardar cliente'),
        300,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Guardar cliente'));
      await tester.pumpAndSettle();
      final saved = api.calls.singleWhere((e) => e.method == 'POST');
      expect(saved.data?['rnc'], '000000002');
      expect(saved.data?['nombre'], 'Nombre consultado');
    },
  );

  testWidgets('producto: reintento de catálogo fallido conserva los otros', (
    tester,
  ) async {
    final api = UiApi()
      ..expected.addAll([
        'GET /apix/productos',
        'GET /apix/catalogos/tasas_itbis',
        'GET /apix/catalogos/unidades_medida',
        'GET /apix/catalogos/bien_servicio',
        'GET /apix/catalogos/tasas_itbis',
      ])
      ..answers.addAll([
        productList([]),
        const ApiFailure(ApiFailureKind.network),
        catalog('unidades_medida', [
          {'codigo': '47', 'nombre': 'Unidad'},
        ]),
        catalog('bien_servicio', [
          {'codigo': '1', 'nombre': 'Bien'},
        ]),
        catalog('tasas_itbis', [
          {'codigo': '18', 'nombre': '18%'},
        ]),
      ]);
    await tester.pumpWidget(wrap(api, const ProductsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar catálogos'), findsOneWidget);
    expect(
      find.textContaining('No hay conexión al cargar catálogo tasas_itbis'),
      findsOneWidget,
    );
    final scrollable = find
        .descendant(
          of: find.byType(ProductFormPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Guardar producto'),
      300,
      scrollable: scrollable,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Guardar producto'),
          )
          .onPressed,
      isNull,
    );
    await tester.scrollUntilVisible(
      find.text('Reintentar catálogos'),
      -300,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Reintentar catálogos'));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar catálogos'), findsNothing);
    expect(api.calls, hasLength(5));
    expect(api.expected, isEmpty);
    expect(api.calls.where((e) => e.method == 'POST'), isEmpty);
  });

  testWidgets(
    'producto: respuesta de unidades no reconocida identifica catálogo',
    (tester) async {
      final api = UiApi()
        ..expected.addAll([
          'GET /apix/productos',
          'GET /apix/catalogos/tasas_itbis',
          'GET /apix/catalogos/unidades_medida',
          'GET /apix/catalogos/bien_servicio',
        ])
        ..answers.addAll([
          productList([]),
          catalog('tasas_itbis', [
            {'codigo': '18', 'nombre': '18%'},
          ]),
          catalog('unidades_medida', [
            {'codigo': 47, 'descripcion': 'Unidad'},
          ]),
          catalog('bien_servicio', [
            {'codigo': '1', 'nombre': 'Bien'},
          ]),
        ]);
      await tester.pumpWidget(wrap(api, const ProductsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Formato no reconocido en catálogo unidades_medida',
        ),
        findsOneWidget,
      );
      expect(api.calls.where((call) => call.method == 'POST'), isEmpty);
    },
  );

  testWidgets(
    'cliente: provincia invalida municipio y descarta respuesta tardía',
    (tester) async {
      final firstMunicipalities = Completer<Map<String, dynamic>>();
      final api = UiApi()
        ..expected.addAll([
          'GET /apix/clientes',
          'GET /apix/catalogos/provincias',
          'GET /apix/catalogos/municipios',
          'GET /apix/catalogos/municipios',
        ])
        ..answers.addAll([
          clientList([], total: 0),
          catalog('provincias', [
            {'codigo': '010000', 'nombre': 'Provincia A'},
            {'codigo': '020000', 'nombre': 'Provincia B'},
          ]),
          firstMunicipalities.future,
          catalog('municipios', [
            {'codigo': '020100', 'nombre': 'Municipio B'},
          ]),
        ]);
      await tester.pumpWidget(wrap(api, const ClientsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      final scrollable = find
          .descendant(
            of: find.byType(ClientFormPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Provincia'),
        300,
        scrollable: scrollable,
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Provincia A').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Provincia B').last);
      await tester.pumpAndSettle();
      expect(api.calls[2].query, {'provincia': '010000'});
      expect(api.calls[3].query, {'provincia': '020000'});
      firstMunicipalities.complete(
        catalog('municipios', [
          {'codigo': '010100', 'nombre': 'Municipio A'},
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('municipality-1-')));
      await tester.pumpAndSettle();
      expect(find.text('Municipio B'), findsWidgets);
      expect(find.text('Municipio A'), findsNothing);
      await tester.tap(find.text('Sin municipio').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sin provincia').last);
      await tester.pumpAndSettle();
      final cleared = tester.widget<DropdownButtonFormField<String>>(
        find.byKey(const ValueKey('municipality-0-')),
      );
      expect(cleared.initialValue, isNull);
      expect(find.text('Municipio B'), findsNothing);
      expect(api.expected, isEmpty);
    },
  );

  testWidgets(
    'cliente: provincias mixtas permiten consulta normal de municipio',
    (tester) async {
      final api = UiApi()
        ..expected.addAll([
          'GET /apix/clientes',
          'GET /apix/catalogos/provincias',
          'GET /apix/catalogos/municipios',
        ])
        ..answers.addAll([
          clientList([], total: 0),
          catalog(
            'provincias',
            List.generate(
              32,
              (index) => {
                'codigo': index < 9
                    ? '${(index + 1).toString().padLeft(2, '0')}0000'
                    : (index + 1) * 10000,
                'nombre': index == 0
                    ? 'Distrito Nacional'
                    : 'Provincia ${index + 1}',
              },
            ),
          ),
          catalog('municipios', [
            {'codigo': '010100', 'nombre': 'Santo Domingo de Guzmán'},
          ]),
        ]);
      await tester.pumpWidget(wrap(api, const ClientsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      final scrollable = find
          .descendant(
            of: find.byType(ClientFormPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byType(DropdownButtonFormField<String>).first,
        300,
        scrollable: scrollable,
      );
      expect(find.text('Diagnosticar municipios (010000)'), findsNothing);
      expect(find.byKey(const ValueKey('province-32-')), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Distrito Nacional').last);
      await tester.pumpAndSettle();
      expect(api.calls[2].query, {'provincia': '010000'});
      expect(api.calls.every((call) => call.method == 'GET'), isTrue);
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const ValueKey('province-32-010000')),
            )
            .initialValue,
        '010000',
      );
      expect(find.byKey(const ValueKey('municipality-1-')), findsOneWidget);
    },
  );
}

Widget wrap(UiApi api, Widget child) => ListenableProvider<PrivateApi>.value(
  value: api,
  child: MaterialApp(home: Scaffold(body: child)),
);

Map<String, dynamic> clientList(
  List<Map<String, dynamic>> items, {
  int page = 1,
  int total = 1,
}) => {
  'ok': true,
  'total': total,
  'pagina': page,
  'por_pagina': 20,
  'clientes': items,
};
Map<String, dynamic> productList(List<Map<String, dynamic>> items) => {
  'ok': true,
  'total': items.length,
  'pagina': 1,
  'por_pagina': 20,
  'categorias': <String>[],
  'productos': items,
};
Map<String, dynamic> catalog(String name, List<Map<String, dynamic>> items) => {
  'ok': true,
  'catalogo': name,
  'total': items.length,
  'items': items,
};

class UiCall {
  UiCall(this.method, this.path, this.query, this.data);
  final String method, path;
  final Map<String, dynamic>? query, data;
}

class UiApi extends ChangeNotifier implements PrivateApi {
  final answers = <Object>[];
  final calls = <UiCall>[];
  final expected = <String>[];
  int epoch = 1;
  bool allow = true;
  @override
  bool get canAccessPrivateArea => allow;
  @override
  int get sessionEpoch => epoch;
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
    calls.add(UiCall(method, path, query, data));
    final answer = answers.removeAt(0);
    if (answer is ApiFailure) throw answer;
    if (answer is Future<Map<String, dynamic>>) return await answer;
    return answer as Map<String, dynamic>;
  }
}

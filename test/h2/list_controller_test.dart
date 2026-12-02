import 'dart:async';

import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/page_result.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/home/private_list_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('resultado de búsqueda obsoleto no reemplaza el nuevo', () async {
    final api = FakeApi();
    final first = Completer<PageResult<String>>();
    final second = Completer<PageResult<String>>();
    final controller = PrivateListController<String>(
      api,
      (q, p) => q == 'a' ? first.future : second.future,
    );
    final a = controller.load(query: 'a');
    final b = controller.load(query: 'b');
    second.complete(
      const PageResult(items: ['nuevo'], total: 1, page: 1, pageSize: 20),
    );
    await b;
    first.complete(
      const PageResult(items: ['viejo'], total: 1, page: 1, pageSize: 20),
    );
    await a;
    expect(controller.items, ['nuevo']);
    controller.dispose();
  });

  test('logout borra lista y respuesta tardía', () async {
    final api = FakeApi();
    final pending = Completer<PageResult<String>>();
    final controller = PrivateListController<String>(
      api,
      (q, p) => pending.future,
    );
    final load = controller.load();
    api.allow = false;
    api.epoch++;
    api.notifyListeners();
    expect(controller.items, isEmpty);
    pending.complete(
      const PageResult(items: ['privado'], total: 1, page: 1, pageSize: 20),
    );
    await load;
    expect(controller.items, isEmpty);
    controller.dispose();
  });

  test('429 bloquea reintento local sin hacerlo automáticamente', () async {
    final api = FakeApi();
    var calls = 0;
    final controller = PrivateListController<String>(api, (q, p) async {
      calls++;
      throw const ApiFailure(
        ApiFailureKind.rateLimited,
        retryAfter: Duration(seconds: 10),
      );
    });
    await controller.load();
    await controller.load();
    expect(calls, 1);
    expect(controller.error?.kind, ApiFailureKind.rateLimited);
    controller.dispose();
  });

  test('paginación usa por_pagina devuelto y conserva datos durante error de actualización', () async {
    final api = FakeApi();
    var failRefresh = false;
    final controller = PrivateListController<String>(api, (q, p) async {
      if (failRefresh) throw const ApiFailure(ApiFailureKind.network);
      return const PageResult(items: ['uno'], total: 21, page: 2, pageSize: 10);
    });
    expect(controller.hasLoaded, isFalse);
    await controller.load(page: 2);
    expect(controller.hasLoaded, isTrue);
    expect(controller.hasNext, isTrue);
    failRefresh = true;
    await controller.load(page: 2);
    expect(controller.items, ['uno']);
    expect(controller.error?.kind, ApiFailureKind.network);
    controller.dispose();
  });

  test('fallo inicial no se interpreta como lista vacía', () async {
    final api = FakeApi();
    final controller = PrivateListController<String>(
      api,
      (q, p) async => throw const ApiFailure(ApiFailureKind.server),
    );
    await controller.load();
    expect(controller.hasLoaded, isFalse);
    expect(controller.items, isEmpty);
    expect(controller.error?.kind, ApiFailureKind.server);
    controller.dispose();
  });
}

class FakeApi extends ChangeNotifier implements PrivateApi {
  bool allow = true;
  int epoch = 1;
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
  }) => throw UnimplementedError();
}

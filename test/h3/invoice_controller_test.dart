import 'dart:async';

import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/invoices/invoice_controller.dart';
import 'package:factura_rd/features/invoices/invoice_location.dart';
import 'package:factura_rd/features/invoices/invoice_models.dart';
import 'package:factura_rd/features/invoices/invoice_repository.dart';
import 'package:factura_rd/features/invoices/uncertain_emission_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final item = InvoiceItemInput.product(productId: 'p1', quantity: 2);
  InvoiceDraft draft() => InvoiceDraft(type: '32', items: [item]);

  test('edición invalida cálculo y descarta respuesta tardía', () async {
    final api = FakeApi();
    final late = Completer<Map<String, dynamic>>();
    api.answers.add(late.future);
    final controller = InvoiceController(
      repository: InvoiceRepository(api),
      api: api,
      location: FakeLocation(),
      store: MemoryStore(),
      ownerId: 'test-user',
    );
    controller.replaceDraft(draft());
    final calculating = controller.calculate();
    controller.replaceDraft(
      InvoiceDraft(
        type: '32',
        items: [InvoiceItemInput.product(productId: 'p1', quantity: 3)],
      ),
    );
    late.complete({'ok': true, 'calculo': calculation()});
    await calculating;
    expect(controller.calculation, isNull);
    expect(controller.canIssue, isFalse);
  });

  test(
    'doble toque realiza un POST, GPS fresco y guarda UID hasta confirmar',
    () async {
      final api = FakeApi();
      api.answers.add({'ok': true, 'calculo': calculation()});
      final sending = Completer<Map<String, dynamic>>();
      api.answers.add(sending.future);
      final store = MemoryStore();
      final location = FakeLocation();
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: location,
        store: store,
        ownerId: 'test-user',
      );
      await controller.initialize();
      controller.replaceDraft(draft());
      await controller.calculate();
      final first = controller.issueConfirmed();
      await Future<void>.delayed(Duration.zero);
      final second = controller.issueConfirmed();
      expect(api.calls.where((e) => e == 'POST /apix/facturas').length, 1);
      expect(location.calls, 1);
      expect(store.value, isNotNull);
      final uid = store.value;
      sending.complete({'ok': true, 'factura': invoice(uid!)});
      await Future.wait([first, second]);
      expect(controller.issued?.dgiiStatus, 'enviado');
      expect(store.value, isNull);
      expect(controller.canIssue, isFalse);
      controller.dispose();
    },
  );

  test(
    'sin GPS bloquea POST; resultado incierto bloquea nuevo intento',
    () async {
      final api = FakeApi();
      api.answers.add({'ok': true, 'calculo': calculation()});
      final location = FakeLocation()
        ..failure = const LocationFailure(LocationFailureKind.denied);
      final store = MemoryStore();
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: location,
        store: store,
        ownerId: 'test-user',
      );
      await controller.initialize();
      controller.replaceDraft(draft());
      await controller.calculate();
      await controller.issueConfirmed();
      expect(api.calls.where((e) => e == 'POST /apix/facturas'), isEmpty);
      expect(controller.locationFailure?.kind, LocationFailureKind.denied);
      location.failure = null;
      api.answers.add(const ApiFailure(ApiFailureKind.server));
      await controller.issueConfirmed();
      expect(controller.pendingUid, isNotNull);
      await controller.issueConfirmed();
      expect(api.calls.where((e) => e == 'POST /apix/facturas').length, 1);
      expect(store.value, controller.pendingUid);
      controller.dispose();
    },
  );

  test('recuperación usa UID exacto y no reemite', () async {
    final api = FakeApi();
    final store = MemoryStore()..value = 'uid-pendiente';
    final controller = InvoiceController(
      repository: InvoiceRepository(api),
      api: api,
      location: FakeLocation(),
      store: store,
      ownerId: 'test-user',
    );
    await controller.initialize();
    expect(controller.pendingUid, 'uid-pendiente');
    api.answers.add({
      'ok': true,
      'total': 1,
      'pagina': 1,
      'facturas': [
        {'id': 'f1', 'uid': 'uid-pendiente'},
      ],
    });
    api.answers.add({'ok': true, 'factura': invoice('uid-pendiente')});
    await controller.recoverPending();
    expect(controller.issued?.id, 'f1');
    expect(store.value, isNull);
    expect(api.calls.where((e) => e == 'POST /apix/facturas'), isEmpty);
    controller.dispose();
  });

  test(
    'polling cada tres segundos termina en estado final sin solaparse',
    () async {
      final api = FakeApi();
      api.answers.add({'ok': true, 'calculo': calculation()});
      final store = MemoryStore();
      final timers = ManualTimers();
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: FakeLocation(),
        store: store,
        ownerId: 'test-user',
        timerFactory: timers.create,
      );
      await controller.initialize();
      controller.replaceDraft(draft());
      await controller.calculate();
      // La respuesta devuelve exactamente el UID enviado.
      api.issueAnswer = (data) => {
        'ok': true,
        'factura': invoice(data!['uid'] as String),
      };
      await controller.issueConfirmed();
      expect(timers.active.single.duration, const Duration(seconds: 3));
      final pending = Completer<Map<String, dynamic>>();
      api.answers.add(pending.future);
      timers.active.single.fire();
      await Future<void>.delayed(Duration.zero);
      expect(api.calls.where((e) => e.endsWith('/estado')).length, 1);
      expect(timers.active, isEmpty);
      pending.complete(status('enviado', false));
      await Future<void>.delayed(Duration.zero);
      expect(timers.active.single.duration, const Duration(seconds: 3));
      api.answers.add(status('aceptado', true));
      timers.active.single.fire();
      await Future<void>.delayed(Duration.zero);
      expect(controller.status?.isFinal, isTrue);
      expect(timers.active, isEmpty);
      controller.dispose();
    },
  );

  test(
    'HTTP 200 rechazado final sin fecha ni track detiene polling sin error',
    () async {
      final api = FakeApi();
      final timers = ManualTimers();
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: FakeLocation(),
        store: MemoryStore(),
        ownerId: 'user-a',
        timerFactory: timers.create,
      );
      await controller.initialize();
      controller.replaceDraft(draft());
      api.answers.add({'ok': true, 'calculo': calculation()});
      await controller.calculate();
      api.issueAnswer = (data) => {
        'ok': true,
        'factura': invoice(data!['uid'] as String),
      };
      await controller.issueConfirmed();
      api.answers.add({
        'ok': true,
        'ncf': 'NCF_SINTETICO',
        'estado_dgii': 'rechazado',
        'nombre_estado': 'Rechazado',
        'cambio': true,
        'es_final': true,
        'mensaje_dgii': 'Motivo fiscal de prueba',
      });
      timers.active.single.fire();
      await Future<void>.delayed(Duration.zero);
      expect(controller.status?.dgiiStatus, 'rechazado');
      expect(controller.status?.isFinal, isTrue);
      expect(controller.error, isNull);
      expect(timers.active, isEmpty);
      expect(api.calls.where((c) => c == 'POST /apix/facturas').length, 1);
      controller.dispose();
    },
  );

  test(
    '201 aceptado aún consulta es_final; segundo plano y 429 pausan',
    () async {
      final api = FakeApi();
      api.answers.add({'ok': true, 'calculo': calculation()});
      api.issueAnswer = (data) => {
        'ok': true,
        'factura': invoice(data!['uid'] as String, state: 'aceptado'),
      };
      final timers = ManualTimers();
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: FakeLocation(),
        store: MemoryStore(),
        ownerId: 'test-user',
        timerFactory: timers.create,
      );
      await controller.initialize();
      controller.replaceDraft(draft());
      await controller.calculate();
      await controller.issueConfirmed();
      controller.setForeground(false);
      expect(timers.active, isEmpty);
      controller.setForeground(true);
      api.answers.add(
        const ApiFailure(
          ApiFailureKind.rateLimited,
          retryAfter: Duration(seconds: 17),
        ),
      );
      timers.active.single.fire();
      await Future<void>.delayed(Duration.zero);
      expect(timers.active.single.duration, const Duration(seconds: 17));
      controller.dispose();
    },
  );

  test('429 de emisión bloquea otro POST hasta Retry-After', () async {
    final api = FakeApi();
    api.answers.add({'ok': true, 'calculo': calculation()});
    api.answers.add(
      const ApiFailure(
        ApiFailureKind.rateLimited,
        retryAfter: Duration(seconds: 17),
        statusCode: 429,
      ),
    );
    final timers = ManualTimers();
    final controller = InvoiceController(
      repository: InvoiceRepository(api),
      api: api,
      location: FakeLocation(),
      store: MemoryStore(),
      ownerId: 'test-user',
      timerFactory: timers.create,
    );
    await controller.initialize();
    controller.replaceDraft(draft());
    await controller.calculate();
    await controller.issueConfirmed();
    expect(controller.isRateLimited, isTrue);
    expect(controller.pendingUid, isNull);
    await controller.issueConfirmed();
    expect(api.calls.where((e) => e == 'POST /apix/facturas').length, 1);
    expect(timers.active.single.duration, const Duration(seconds: 17));
    timers.active.single.fire();
    expect(controller.canIssue, isTrue);
    controller.dispose();
  });

  test('fallos de GPS y coordenadas inválidas nunca envían POST', () async {
    for (final kind in LocationFailureKind.values) {
      final api = FakeApi()
        ..answers.add({'ok': true, 'calculo': calculation()});
      final location = FakeLocation()..failure = LocationFailure(kind);
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: location,
        store: MemoryStore(),
        ownerId: 'test-user',
      );
      await controller.initialize();
      controller.replaceDraft(draft());
      await controller.calculate();
      await controller.issueConfirmed();
      expect(controller.locationFailure?.kind, kind);
      expect(api.calls.where((e) => e == 'POST /apix/facturas'), isEmpty);
      controller.dispose();
    }
  });

  test(
    'dos facturas en la misma sesión usan UIDs distintos y un POST cada una',
    () async {
      final api = FakeApi();
      final store = MemoryStore();
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: FakeLocation(),
        store: store,
        ownerId: 'user-a',
      );
      await controller.initialize();
      api.issueAnswer = (data) => {
        'ok': true,
        'factura': invoice(data!['uid'] as String),
      };
      String? firstUid;
      for (var i = 0; i < 2; i++) {
        api.answers.add({'ok': true, 'calculo': calculation()});
        controller.replaceDraft(draft());
        await controller.calculate();
        await controller.issueConfirmed();
        expect(controller.issued, isNotNull);
        if (i == 0) {
          firstUid = controller.issued!.uid;
          expect(controller.startNewInvoice(), isTrue);
          expect(controller.draft.items, isEmpty);
          expect(controller.issued, isNull);
          expect(firstUid, isNotEmpty);
        } else {
          expect(controller.issued!.uid, isNot(firstUid));
        }
      }
      final posts = api.calls.where((call) => call == 'POST /apix/facturas');
      expect(posts.length, 2);
      controller.dispose();
    },
  );

  test(
    'lectura segura puede reintentarse; fallo de escritura impide POST',
    () async {
      final api = FakeApi();
      final store = MemoryStore()..failRead = true;
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: FakeLocation(),
        store: store,
        ownerId: 'user-a',
      );
      await controller.initialize();
      expect(controller.storageUnavailable, isTrue);
      store.failRead = false;
      await controller.retryStorageRead();
      expect(controller.storageUnavailable, isFalse);
      api.answers.add({'ok': true, 'calculo': calculation()});
      controller.replaceDraft(draft());
      await controller.calculate();
      store.failWrite = true;
      await controller.issueConfirmed();
      expect(api.calls.where((e) => e == 'POST /apix/facturas'), isEmpty);
      expect(controller.storageUnavailable, isTrue);
      controller.dispose();
    },
  );

  test('cambio de sesión durante GPS impide transmisión', () async {
    final api = FakeApi();
    final location = DelayedLocation();
    final controller = InvoiceController(
      repository: InvoiceRepository(api),
      api: api,
      location: location,
      store: MemoryStore(),
      ownerId: 'user-a',
    );
    await controller.initialize();
    controller.replaceDraft(draft());
    api.answers.add({'ok': true, 'calculo': calculation()});
    await controller.calculate();
    final issuing = controller.issueConfirmed();
    api.changeSession(available: false);
    location.complete();
    await issuing;
    expect(api.calls.where((e) => e == 'POST /apix/facturas'), isEmpty);
    controller.dispose();
  });

  test(
    'confirmación bloquea edición tardía y transmite borrador confirmado',
    () async {
      final api = FakeApi();
      api.answers.add({'ok': true, 'calculo': calculation()});
      api.issueAnswer = (data) => {
        'ok': true,
        'factura': invoice(data!['uid'] as String),
      };
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: FakeLocation(),
        store: MemoryStore(),
        ownerId: 'user-a',
      );
      await controller.initialize();
      controller.replaceDraft(draft());
      await controller.calculate();
      final ticket = controller.beginConfirmation()!;
      controller.replaceDraft(const InvoiceDraft(type: '31', items: []));
      expect(controller.draft.type, '32');
      await controller.issueConfirmed(ticket);
      expect(api.calls.where((e) => e == 'POST /apix/facturas').length, 1);
      controller.dispose();
    },
  );

  test(
    'cambio de sesión durante POST conserva el marcador del usuario original',
    () async {
      final api = FakeApi();
      final store = MemoryStore();
      final posted = Completer<Map<String, dynamic>>();
      api.answers.add({'ok': true, 'calculo': calculation()});
      api.answers.add(posted.future);
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: FakeLocation(),
        store: store,
        ownerId: 'user-a',
      );
      await controller.initialize();
      controller.replaceDraft(draft());
      await controller.calculate();
      final issuing = controller.issueConfirmed();
      await Future<void>.delayed(Duration.zero);
      final uid = store.value;
      expect(uid, isNotNull);
      api.changeSession(available: false);
      posted.complete({'ok': true, 'factura': invoice(uid!)});
      await issuing;
      expect(store.value, uid);
      controller.dispose();
    },
  );

  test(
    'cambio de sesión durante recuperación conserva UID pendiente',
    () async {
      final api = FakeApi();
      final store = MemoryStore()..value = 'uid-pendiente';
      final listing = Completer<Map<String, dynamic>>();
      api.answers.add(listing.future);
      final controller = InvoiceController(
        repository: InvoiceRepository(api),
        api: api,
        location: FakeLocation(),
        store: store,
        ownerId: 'user-a',
      );
      await controller.initialize();
      final recovering = controller.recoverPending();
      api.changeSession(available: false);
      listing.complete({'ok': true, 'total': 0, 'pagina': 1, 'facturas': []});
      await recovering;
      expect(store.value, 'uid-pendiente');
      expect(api.calls.where((e) => e == 'POST /apix/facturas'), isEmpty);
      controller.dispose();
    },
  );

  test('sin coincidencia o detalle con otro UID mantiene bloqueo', () async {
    final api = FakeApi();
    final store = MemoryStore()..value = 'uid-pendiente';
    final controller = InvoiceController(
      repository: InvoiceRepository(api),
      api: api,
      location: FakeLocation(),
      store: store,
      ownerId: 'user-a',
    );
    await controller.initialize();
    api.answers.add({'ok': true, 'total': 0, 'pagina': 1, 'facturas': []});
    await controller.recoverPending();
    expect(store.value, 'uid-pendiente');
    api.answers.add({
      'ok': true,
      'total': 1,
      'pagina': 1,
      'facturas': [
        {'id': 'f1', 'uid': 'uid-pendiente'},
      ],
    });
    api.answers.add({'ok': true, 'factura': invoice('otro-uid')});
    await controller.recoverPending();
    expect(store.value, 'uid-pendiente');
    expect(controller.issued, isNull);
    expect(api.calls.where((e) => e == 'POST /apix/facturas'), isEmpty);
    controller.dispose();
  });

  test('resultado recuperado persiste aunque falle clear; solo se reintenta limpieza', () async {
    final api = FakeApi();
    final store = MemoryStore()
      ..value = 'uid-pendiente'
      ..failClear = true;
    final controller = InvoiceController(
      repository: InvoiceRepository(api),
      api: api,
      location: FakeLocation(),
      store: store,
      ownerId: 'user-a',
    );
    await controller.initialize();
    api.answers.add({
      'ok': true,
      'total': 1,
      'pagina': 1,
      'facturas': [
        {'id': 'f1', 'uid': 'uid-pendiente'},
      ],
    });
    api.answers.add({'ok': true, 'factura': invoice('uid-pendiente')});
    await controller.recoverPending();
    expect(controller.issued?.id, 'f1');
    expect(controller.outcome, EmissionOutcome.cleanupFailed);
    expect(store.value, 'uid-pendiente');
    store.failClear = false;
    await controller.retryMarkerCleanup();
    expect(controller.pendingUid, isNull);
    expect(api.calls.where((e) => e == 'POST /apix/facturas'), isEmpty);
    controller.dispose();
  });
}

Map<String, dynamic> calculation() => {
  'tipo_ecf': '32',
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
};
Map<String, dynamic> invoice(String uid, {String state = 'enviado'}) => {
  'id': 'f1',
  'uid': uid,
  'tipo_ecf': '32',
  'ncf': 'NCF_TEST',
  'total': 118,
  'estado_dgii': state,
};
Map<String, dynamic> status(String state, bool finalState) => {
  'ok': true,
  'ncf': 'NCF_TEST',
  'track_id': null,
  'estado_dgii': state,
  'nombre_estado': state,
  'cambio': true,
  'es_final': finalState,
  'mensaje_dgii': null,
  'consultado_en': '2026-12-02T12:00:00Z',
  'sugerencia': null,
};

class FakeApi extends ChangeNotifier implements PrivateApi {
  final answers = <Object>[];
  final calls = <String>[];
  Map<String, dynamic> Function(Map<String, dynamic>?)? issueAnswer;
  bool access = true;
  int epoch = 1;
  void changeSession({required bool available}) {
    access = available;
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
    if (path == '/apix/facturas' && method == 'POST' && issueAnswer != null) {
      return issueAnswer!(data);
    }
    final answer = answers.removeAt(0);
    if (answer is ApiFailure) throw answer;
    return await Future<Map<String, dynamic>>.value(answer as dynamic);
  }
}

class ManualTimers {
  final timers = <ManualTimer>[];
  Timer create(Duration duration, void Function() callback) {
    final timer = ManualTimer(duration, callback);
    timers.add(timer);
    return timer;
  }

  List<ManualTimer> get active => timers.where((e) => e.isActive).toList();
}

class ManualTimer implements Timer {
  ManualTimer(this.duration, this.callback);
  final Duration duration;
  final void Function() callback;
  bool active = true;
  void fire() {
    if (!active) return;
    active = false;
    callback();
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

class FakeLocation implements InvoiceLocation {
  int calls = 0;
  LocationFailure? failure;
  @override
  Future<GeoPoint> current() async {
    calls++;
    if (failure != null) throw failure!;
    return const GeoPoint(18.5, -69.9);
  }
}

class DelayedLocation implements InvoiceLocation {
  final point = Completer<GeoPoint>();
  @override
  Future<GeoPoint> current() => point.future;
  void complete() => point.complete(const GeoPoint(18.5, -69.9));
}

class MemoryStore implements UncertainEmissionStore {
  String? value;
  bool failRead = false, failWrite = false, failClear = false;
  @override
  Future<PendingEmissionState> read(String ownerId) async {
    if (failRead) throw StateError('read');
    return PendingEmissionState(uid: value);
  }

  @override
  Future<void> write(String ownerId, String uid) async {
    if (failWrite) throw StateError('write');
    value = uid;
  }

  @override
  Future<void> clear(String ownerId, String uid) async {
    if (failClear) throw StateError('clear');
    value = null;
  }
}

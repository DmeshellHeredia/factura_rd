import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';
import 'invoice_location.dart';
import 'invoice_models.dart';
import 'invoice_repository.dart';
import 'uncertain_emission_store.dart';

enum EmissionOutcome {
  idle,
  localFailure,
  rejected,
  uncertain,
  recovered,
  storageUnavailable,
  cleanupFailed,
  legacyUnowned,
  ambiguous,
}

class InvoiceConfirmation {
  const InvoiceConfirmation(
    this.draft,
    this.calculation,
    this.revision,
    this.epoch,
  );
  final InvoiceDraft draft;
  final InvoiceCalculation calculation;
  final int revision, epoch;
}

class InvoiceController extends ChangeNotifier {
  InvoiceController({
    required this.repository,
    required this.api,
    required this.location,
    required this.store,
    required this.ownerId,
    Timer Function(Duration, void Function())? timerFactory,
  }) : _timerFactory = timerFactory ?? Timer.new,
       _sessionEpoch = api.sessionEpoch {
    api.addListener(_onSession);
  }

  final InvoiceRepository repository;
  final PrivateApi api;
  final InvoiceLocation location;
  final UncertainEmissionStore store;
  final String ownerId;
  final Timer Function(Duration, void Function()) _timerFactory;
  int _sessionEpoch;
  int _revision = 0;
  int _trackingGeneration = 0;
  Timer? _pollTimer, _rateTimer;
  bool _disposed = false, _visible = true, _foreground = true;
  bool loadingPending = true,
      calculating = false,
      sending = false,
      recovering = false,
      polling = false;
  bool confirming = false, storageUnavailable = false, legacyUnowned = false;
  EmissionOutcome outcome = EmissionOutcome.idle;
  InvoiceDraft draft = const InvoiceDraft(type: '32', items: []);
  InvoiceCalculation? calculation;
  IssuedInvoice? issued;
  InvoiceStatus? status;
  String? pendingUid, notice;
  ApiFailure? error;
  LocationFailure? locationFailure;
  DateTime? rateBlockedUntil;

  bool get isRateLimited => rateBlockedUntil?.isAfter(DateTime.now()) ?? false;

  bool get canIssue =>
      !loadingPending &&
      !confirming &&
      !storageUnavailable &&
      !legacyUnowned &&
      !sending &&
      !calculating &&
      pendingUid == null &&
      issued == null &&
      calculation != null &&
      calculation!.validToIssue &&
      !isRateLimited &&
      error == null &&
      api.canAccessPrivateArea;

  bool get editingLocked =>
      confirming ||
      sending ||
      recovering ||
      pendingUid != null ||
      issued != null;

  InvoiceConfirmation? beginConfirmation() {
    if (!canIssue) return null;
    confirming = true;
    final ticket = InvoiceConfirmation(
      draft,
      calculation!,
      _revision,
      api.sessionEpoch,
    );
    _notify();
    return ticket;
  }

  void cancelConfirmation(InvoiceConfirmation ticket) {
    if (confirming) {
      confirming = false;
      _notify();
    }
  }

  bool _ticketCurrent(InvoiceConfirmation ticket) =>
      _current(ticket.epoch) &&
      _revision == ticket.revision &&
      identical(draft, ticket.draft) &&
      identical(calculation, ticket.calculation);

  Future<void> initialize() => retryStorageRead();

  Future<void> retryStorageRead() async {
    if (sending || recovering) return;
    final epoch = api.sessionEpoch;
    loadingPending = true;
    storageUnavailable = true;
    _notify();
    try {
      final state = await store.read(ownerId);
      if (!_current(epoch)) return;
      if (state.uid != null && (state.uid!.isEmpty || state.uid!.length > 40)) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      pendingUid = state.uid;
      legacyUnowned = state.legacyUnowned;
      storageUnavailable = false;
      outcome = legacyUnowned
          ? EmissionOutcome.legacyUnowned
          : pendingUid != null
          ? EmissionOutcome.uncertain
          : EmissionOutcome.idle;
      notice = legacyUnowned
          ? 'Existe una emisión antigua sin propietario verificable. Consulta al responsable académico antes de emitir.'
          : pendingUid == null
          ? null
          : 'Existe una emisión incierta. Compruébala antes de continuar.';
    } catch (_) {
      if (!_current(epoch)) return;
      storageUnavailable = true;
      outcome = EmissionOutcome.storageUnavailable;
      notice = 'No se pudo comprobar el estado de la emisión anterior. La emisión está bloqueada.';
    } finally {
      loadingPending = false;
      _notify();
    }
  }

  void replaceDraft(InvoiceDraft value) {
    if (editingLocked || storageUnavailable || legacyUnowned) return;
    draft = value;
    calculation = null;
    error = null;
    locationFailure = null;
    notice = null;
    _revision++;
    _notify();
  }

  Future<void> calculate() async {
    if (calculating ||
        sending ||
        confirming ||
        storageUnavailable ||
        legacyUnowned ||
        issued != null ||
        pendingUid != null ||
        !api.canAccessPrivateArea ||
        isRateLimited) {
      return;
    }
    final revision = _revision;
    final epoch = api.sessionEpoch;
    calculating = true;
    error = null;
    notice = null;
    _notify();
    try {
      final result = await repository.calculate(draft);
      if (_current(epoch) && revision == _revision) calculation = result;
    } on ApiFailure catch (e) {
      if (_current(epoch) && revision == _revision) {
        error = e;
        if (e.kind == ApiFailureKind.rateLimited) {
          _blockFor(e.retryAfter ?? const Duration(seconds: 60));
        }
      }
    } finally {
      calculating = false;
      _notify();
    }
  }

  Future<void> issueConfirmed([InvoiceConfirmation? ticket]) async {
    final confirmation = ticket ?? beginConfirmation();
    if (confirmation == null ||
        !confirming ||
        !_ticketCurrent(confirmation) ||
        sending) {
      return;
    }
    final epoch = confirmation.epoch;
    sending = true;
    error = null;
    locationFailure = null;
    notice = 'Obteniendo ubicación actual del dispositivo…';
    _notify();
    try {
      final point = await location.current();
      if (!_ticketCurrent(confirmation)) return;
      if (!point.isValid) {
        throw const LocationFailure(LocationFailureKind.invalid);
      }
      final uid = _newUid();
      final toSend = InvoiceDraft(
        type: confirmation.draft.type,
        clientId: confirmation.draft.clientId,
        receiverRnc: confirmation.draft.receiverRnc,
        receiverName: confirmation.draft.receiverName,
        items: confirmation.draft.items,
        location: point,
        uid: uid,
      );
      // Toda validación local debe ocurrir antes de persistir el marcador.
      toSend.issuePayload();
      // La persistencia precede al POST; si falla, no hay transmisión.
      try {
        await store.write(ownerId, uid);
      } catch (_) {
        if (_current(epoch)) {
          storageUnavailable = true;
          outcome = EmissionOutcome.storageUnavailable;
          notice = 'No se pudo confirmar el almacenamiento seguro. Reintenta su lectura; no se envió la factura.';
        }
        return;
      }
      pendingUid = uid;
      if (!_ticketCurrent(confirmation)) {
        try {
          await store.clear(ownerId, uid);
          pendingUid = null;
        } catch (_) {
          outcome = EmissionOutcome.cleanupFailed;
        }
        return;
      }
      notice =
          'Enviando factura. No cierres la aplicación hasta ver el resultado.';
      _notify();
      final result = await repository.issue(toSend);
      if (!_current(epoch)) {
        return; // El UID persiste tras logout o cancelación.
      }
      issued = result;
      outcome = EmissionOutcome.recovered;
      try {
        await store.clear(ownerId, uid);
        pendingUid = null;
      } catch (_) {
        outcome = EmissionOutcome.cleanupFailed;
        // La factura ya se conoce, pero el bloqueo persistente debe resolverse.
        notice = 'Factura recibida; no se pudo limpiar el estado local. Revisa antes de otra emisión.';
      }
      if (pendingUid == null) {
        notice =
            'Factura recibida. La aceptación DGII se consulta por separado.';
      }
      _schedulePoll();
    } on LocationFailure catch (e) {
      if (_current(epoch)) {
        locationFailure = e;
        outcome = EmissionOutcome.localFailure;
        notice = null;
      }
    } on ApiFailure catch (e) {
      if (_current(epoch)) {
        error = e;
        if (pendingUid == null) {
          outcome = EmissionOutcome.localFailure;
          notice = 'La factura no se transmitió. Corrige el borrador y vuelve a calcular.';
          return;
        }
        if (e.kind == ApiFailureKind.rateLimited) {
          _blockFor(e.retryAfter ?? const Duration(seconds: 60));
        }
        if (e.kind == ApiFailureKind.uncertain) {
          outcome = EmissionOutcome.uncertain;
          notice = 'Resultado incierto. No vuelvas a emitir; comprueba el UID mediante la consulta segura.';
        } else if ((e.statusCode == 422 &&
                e.kind == ApiFailureKind.validation) ||
            (e.statusCode == 429 && e.kind == ApiFailureKind.rateLimited)) {
          outcome = EmissionOutcome.rejected;
          // Solo respuestas de rechazo confirmado liberan el intento.
          try {
            await store.clear(ownerId, pendingUid!);
            pendingUid = null;
          } catch (_) {
            outcome = EmissionOutcome.cleanupFailed;
            notice = 'No se pudo limpiar el estado local. Comprueba la emisión antes de repetir.';
          }
        } else {
          outcome = EmissionOutcome.uncertain;
        }
      }
    } catch (_) {
      if (_current(epoch)) {
        if (pendingUid != null) {
          outcome = EmissionOutcome.uncertain;
          error = const ApiFailure(ApiFailureKind.uncertain);
          notice = 'Resultado incierto. Comprueba la emisión antes de repetir.';
        } else {
          outcome = EmissionOutcome.localFailure;
          notice = 'No se pudo guardar el intento de emisión. No se envió la factura.';
        }
      }
    } finally {
      sending = false;
      confirming = false;
      _notify();
    }
  }

  Future<void> recoverPending() async {
    final uid = pendingUid;
    if (uid == null ||
        recovering ||
        sending ||
        !api.canAccessPrivateArea ||
        storageUnavailable ||
        legacyUnowned ||
        issued != null) {
      return;
    }
    final epoch = api.sessionEpoch;
    recovering = true;
    error = null;
    notice = null;
    _notify();
    try {
      final id = await repository.findIdByUid(uid);
      if (!_current(epoch)) return;
      if (id == null) {
        outcome = EmissionOutcome.uncertain;
        notice = 'No aparece una coincidencia exacta por UID. El resultado sigue incierto; no reemitas.';
        return;
      }
      final invoice = await repository.get(id);
      if (!_current(epoch)) return;
      if (invoice.uid != uid) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      issued = invoice;
      outcome = EmissionOutcome.recovered;
      try {
        await store.clear(ownerId, uid);
        pendingUid = null;
        notice = 'Emisión recuperada por UID. Consulta el estado DGII.';
      } catch (_) {
        outcome = EmissionOutcome.cleanupFailed;
        notice = 'Factura recuperada; falló la limpieza del marcador. Reintenta solo la limpieza.';
      }
      _schedulePoll();
    } on ApiFailure catch (e) {
      if (_current(epoch)) {
        error = e;
        outcome = e.kind == ApiFailureKind.ambiguous
            ? EmissionOutcome.ambiguous
            : EmissionOutcome.uncertain;
        notice = e.kind == ApiFailureKind.ambiguous
            ? 'Varias facturas coinciden con el UID. Solicita comprobación al responsable académico; no reemitas.'
            : 'No se pudo confirmar la emisión. El UID sigue bloqueado.';
      }
    } catch (_) {
      if (_current(epoch)) {
        notice = 'No se pudo comprobar la emisión. El UID sigue bloqueado.';
      }
    } finally {
      recovering = false;
      _notify();
    }
  }

  Future<void> retryMarkerCleanup() async {
    final uid = pendingUid;
    if (uid == null ||
        issued == null ||
        sending ||
        recovering ||
        outcome != EmissionOutcome.cleanupFailed ||
        !api.canAccessPrivateArea) {
      return;
    }
    recovering = true;
    _notify();
    try {
      final persisted = await store.read(ownerId);
      if (persisted.legacyUnowned ||
          (persisted.uid != null && persisted.uid != uid)) {
        throw const PendingStoreConflict();
      }
      if (persisted.uid == uid) await store.clear(ownerId, uid);
      pendingUid = null;
      outcome = EmissionOutcome.recovered;
      notice = 'Marcador local limpiado. La factura no fue reenviada.';
    } catch (_) {
      notice = 'No se pudo limpiar el marcador. Reintenta más tarde sin volver a emitir.';
    } finally {
      recovering = false;
      _notify();
    }
  }

  bool get canStartNew =>
      issued != null &&
      pendingUid == null &&
      !sending &&
      !recovering &&
      !confirming &&
      !storageUnavailable &&
      api.canAccessPrivateArea;

  bool startNewInvoice() {
    if (!canStartNew) return false;
    _pollTimer?.cancel();
    _trackingGeneration++;
    draft = const InvoiceDraft(type: '32', items: []);
    calculation = null;
    issued = null;
    status = null;
    error = null;
    locationFailure = null;
    notice = null;
    outcome = EmissionOutcome.idle;
    _revision++;
    _notify();
    return true;
  }

  void setVisible(bool value) {
    _visible = value;
    if (value) {
      _schedulePoll();
    } else {
      _pollTimer?.cancel();
    }
  }

  void setForeground(bool value) {
    _foreground = value;
    if (value) {
      _schedulePoll();
    } else {
      _pollTimer?.cancel();
    }
  }

  void resumePolling() {
    error = null;
    _schedulePoll();
    _notify();
  }

  void _schedulePoll([Duration delay = const Duration(seconds: 3)]) {
    _pollTimer?.cancel();
    if (_disposed ||
        !_visible ||
        !_foreground ||
        !api.canAccessPrivateArea ||
        issued == null ||
        (status?.isFinal ?? false) ||
        polling) {
      return;
    }
    _pollTimer = _timerFactory(delay, () {
      unawaited(_pollOnce());
    });
  }

  Future<void> _pollOnce() async {
    if (polling ||
        !_visible ||
        !_foreground ||
        issued == null ||
        !api.canAccessPrivateArea ||
        _disposed) {
      return;
    }
    final epoch = api.sessionEpoch;
    final generation = _trackingGeneration;
    final invoiceId = issued!.id;
    polling = true;
    _notify();
    try {
      final result = await repository.status(invoiceId);
      if (!_current(epoch) || generation != _trackingGeneration) return;
      status = result;
      error = null;
      if (!result.isFinal) _schedulePoll();
    } on ApiFailure catch (e) {
      if (_current(epoch) && generation == _trackingGeneration) {
        error = e;
        if (e.kind == ApiFailureKind.rateLimited) {
          _schedulePoll(e.retryAfter ?? const Duration(seconds: 60));
        }
      }
    } finally {
      polling = false;
      // _schedulePoll no se llama hasta que polling sea false.
      if (_current(epoch) &&
          generation == _trackingGeneration &&
          error == null &&
          !(status?.isFinal ?? false)) {
        _schedulePoll();
      }
      if (_current(epoch) &&
          generation == _trackingGeneration &&
          error?.kind == ApiFailureKind.rateLimited) {
        _schedulePoll(error!.retryAfter ?? const Duration(seconds: 60));
      }
      _notify();
    }
  }

  void _onSession() {
    if (api.sessionEpoch == _sessionEpoch && api.canAccessPrivateArea) return;
    _sessionEpoch = api.sessionEpoch;
    _pollTimer?.cancel();
    _trackingGeneration++;
    confirming = false;
    draft = const InvoiceDraft(type: '32', items: []);
    calculation = null;
    issued = null;
    status = null;
    pendingUid = null;
    _revision++;
    _notify();
  }

  void _blockFor(Duration delay) {
    rateBlockedUntil = DateTime.now().add(delay);
    _rateTimer?.cancel();
    _rateTimer = _timerFactory(delay, () {
      rateBlockedUntil = null;
      if (error?.kind == ApiFailureKind.rateLimited) error = null;
      _notify();
    });
  }

  bool _current(int epoch) =>
      !_disposed && api.canAccessPrivateArea && api.sessionEpoch == epoch;

  String _newUid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return 'h3-${bytes.map((e) => e.toRadixString(16).padLeft(2, '0')).join()}';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    _rateTimer?.cancel();
    api.removeListener(_onSession);
    super.dispose();
  }
}

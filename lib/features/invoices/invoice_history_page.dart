import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';
import 'invoice_history_repository.dart';
import 'invoice_models.dart';
import '../profile/invoice_attachments.dart';

String money(num? value) => value == null
    ? 'No disponible'
    : 'RD\$ ${NumberFormat('#,##0.00', 'en_US').format(value)}';

abstract interface class HistoryExternalActions {
  Future<bool> openPdf(Uint8List bytes);
  Future<void> sharePdf(Uint8List bytes);
  Future<void> shareLink(String url);
}

class DeviceHistoryActions implements HistoryExternalActions {
  @override
  Future<bool> openPdf(Uint8List bytes) async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}factura.pdf');
    await file.writeAsBytes(bytes, flush: true);
    final result = await OpenFilex.open(file.path, type: 'application/pdf');
    return result.type == ResultType.done;
  }

  @override
  Future<void> sharePdf(Uint8List bytes) => SharePlus.instance
      .share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
          fileNameOverrides: const ['factura.pdf'],
        ),
      )
      .then((_) {});

  @override
  Future<void> shareLink(String url) =>
      SharePlus.instance.share(ShareParams(uri: Uri.parse(url))).then((_) {});
}

class InvoiceHistoryPage extends StatefulWidget {
  const InvoiceHistoryPage({
    super.key,
    required this.onNew,
    this.repository,
    this.actions,
  });
  final VoidCallback onNew;
  final InvoiceHistoryRepository? repository;
  final HistoryExternalActions? actions;
  @override
  State<InvoiceHistoryPage> createState() => _InvoiceHistoryPageState();
}

class _InvoiceHistoryPageState extends State<InvoiceHistoryPage> {
  late final PrivateApi api;
  late final InvoiceHistoryRepository repo;
  late final HistoryExternalActions actions;
  final search = TextEditingController();
  final items = <HistoryInvoice>[];
  final createdLinks = <String, String>{};
  final uncertainLinks = <String>{};
  int generation = 0, page = 0, total = 0, epoch = 0;
  String? type, notice;
  ApiFailure? error;
  HistoryInvoice? detail;
  List<HistoryInvoice>? mapInvoices;
  InvoiceStatus? status;
  bool busy = false, actionBusy = false, linkBusy = false;
  DateTime? retryUntil;
  Timer? retryTimer;
  bool get rateLimited => retryUntil?.isAfter(DateTime.now()) ?? false;

  void _startRateLimit(ApiFailure failure) {
    if (failure.kind == ApiFailureKind.rateLimited) {
      final delay = failure.retryAfter ?? const Duration(seconds: 60);
      retryUntil = DateTime.now().add(delay);
      retryTimer?.cancel();
      retryTimer = Timer(delay, () {
        if (mounted) setState(() => retryUntil = null);
      });
    }
  }

  void _recordFailure(ApiFailure failure) {
    _startRateLimit(failure);
    setState(() => error = failure);
  }

  @override
  void initState() {
    super.initState();
    api = context.read<PrivateApi>();
    repo = widget.repository ?? InvoiceHistoryRepository(api);
    actions = widget.actions ?? DeviceHistoryActions();
    epoch = api.sessionEpoch;
    api.addListener(_sessionChanged);
    search.addListener(_refresh);
    _load(reset: true);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _sessionChanged() {
    if (api.canAccessPrivateArea && api.sessionEpoch == epoch) return;
    generation++;
    setState(() {
      items.clear();
      detail = null;
      mapInvoices = null;
      status = null;
      error = null;
      notice = null;
      createdLinks.clear();
      uncertainLinks.clear();
    });
  }

  bool _current(int requestEpoch, int requestGeneration) =>
      mounted &&
      api.canAccessPrivateArea &&
      api.sessionEpoch == requestEpoch &&
      generation == requestGeneration;

  Future<void> _load({required bool reset}) async {
    if (busy || rateLimited || !api.canAccessPrivateArea) return;
    final requestEpoch = api.sessionEpoch;
    final requestGeneration = ++generation;
    final nextPage = reset ? 1 : page + 1;
    setState(() {
      busy = true;
      error = null;
      notice = null;
      if (reset) {
        items.clear();
        page = 0;
        total = 0;
      }
    });
    try {
      final result = await repo.list(page: nextPage, type: type);
      if (!_current(requestEpoch, requestGeneration)) return;
      final pageIds = result.items.map((entry) => entry.id).toSet();
      if (pageIds.length != result.items.length ||
          items.length + result.items.length > result.total) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      if (!reset &&
          (result.total != total ||
              result.items.any(
                (entry) => items.any((old) => old.id == entry.id),
              ) ||
              (result.items.isEmpty && items.length < total))) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      setState(() {
        items.addAll(result.items);
        page = result.page;
        total = result.total;
      });
    } on ApiFailure catch (e) {
      if (_current(requestEpoch, requestGeneration)) _recordFailure(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _open(HistoryInvoice entry) async {
    if (busy || actionBusy || rateLimited) return;
    final requestEpoch = api.sessionEpoch, requestGeneration = ++generation;
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      final value = await repo.detail(entry.id);
      if (!_current(requestEpoch, requestGeneration)) return;
      setState(() {
        detail = value;
        status = null;
      });
    } on ApiFailure catch (e) {
      if (_current(requestEpoch, requestGeneration)) _recordFailure(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _openMap() async {
    if (busy || rateLimited) return;
    final requestEpoch = api.sessionEpoch, requestGeneration = ++generation;
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      final all = await repo.allForMap(type: type);
      if (_current(requestEpoch, requestGeneration)) {
        setState(
          () => mapInvoices = all
              .where((entry) => entry.location != null)
              .toList(),
        );
      }
    } on ApiFailure catch (e) {
      if (_current(requestEpoch, requestGeneration)) _recordFailure(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _updateStatus() async {
    final invoice = detail;
    if (invoice == null || busy || rateLimited) return;
    final requestEpoch = api.sessionEpoch, requestGeneration = generation;
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      final value = await repo.status(invoice.id);
      if (_current(requestEpoch, requestGeneration)) {
        setState(() {
          status = value;
          if (value.isFinal && !value.changed) {
            notice =
                'Consulta completada. El estado continúa '
                '${_stateLabel(value.dgiiStatus)}.';
          } else {
            notice =
                'Consulta completada. Estado: '
                '${_stateLabel(value.dgiiStatus)}.';
          }
        });
      }
    } on ApiFailure catch (e) {
      if (_current(requestEpoch, requestGeneration)) _recordFailure(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pdf({required bool share}) async {
    final invoice = detail;
    if (invoice == null || actionBusy || rateLimited) return;
    final requestEpoch = api.sessionEpoch, requestGeneration = generation;
    setState(() {
      actionBusy = true;
      error = null;
      notice = null;
    });
    try {
      final bytes = await repo.pdf(invoice.id);
      if (!_current(requestEpoch, requestGeneration)) return;
      if (share) {
        await actions.sharePdf(bytes);
      } else if (!await actions.openPdf(bytes)) {
        if (_current(requestEpoch, requestGeneration)) {
          setState(
            () =>
                notice = 'No hay una aplicación disponible para abrir el PDF.',
          );
        }
      }
    } on ApiFailure catch (e) {
      if (_current(requestEpoch, requestGeneration)) _recordFailure(e);
    } catch (_) {
      if (_current(requestEpoch, requestGeneration)) {
        setState(() => notice = 'No se pudo abrir o compartir el PDF.');
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  Future<void> _shareLink() async {
    final invoice = detail;
    if (invoice == null ||
        actionBusy ||
        busy ||
        rateLimited ||
        uncertainLinks.contains(invoice.id)) {
      return;
    }
    final requestEpoch = api.sessionEpoch, requestGeneration = generation;
    setState(() {
      actionBusy = true;
      linkBusy = true;
      error = null;
      notice = null;
    });
    try {
      var url = createdLinks[invoice.id];
      if (url == null) {
        final link = await repo.createShareLink(invoice.id);
        if (!_current(requestEpoch, requestGeneration)) return;
        url = link.url;
        createdLinks[invoice.id] = url;
      }
      if (!_current(requestEpoch, requestGeneration)) return;
      repo.recordShareStage('hoja_compartir_invocada');
      try {
        await actions.shareLink(url);
        if (_current(requestEpoch, requestGeneration)) {
          repo.recordShareStage('hoja_compartir_abierta');
          setState(
            () => notice = 'Enlace creado. Puedes volver a compartirlo.',
          );
        }
      } catch (_) {
        if (_current(requestEpoch, requestGeneration)) {
          repo.recordShareStage('hoja_compartir_fallida');
          setState(
            () => notice =
                'El enlace se creó, pero no se pudo abrir '
                'la hoja de compartir. Puedes abrirla otra vez sin crear otro enlace.',
          );
        }
      }
    } on ApiFailure catch (e) {
      if (_current(requestEpoch, requestGeneration)) {
        if (e.kind == ApiFailureKind.uncertain ||
            e.kind == ApiFailureKind.invalidResponse) {
          uncertainLinks.add(invoice.id);
          setState(
            () => notice =
                'La solicitud pudo haber llegado al servidor y el enlace pudo haberse '
                'creado, pero no se pudo confirmar su formato. '
                'Comprueba el portal antes de solicitar otro.',
          );
        } else if (e.kind == ApiFailureKind.rateLimited) {
          _startRateLimit(e);
          setState(
            () => notice =
                'Se alcanzó el límite al crear el enlace. '
                'Espera antes de solicitar otro.',
          );
        } else {
          setState(
            () => notice =
                'No se pudo crear el enlace temporal. '
                'Verifica el estado de la sesión antes de intentarlo de nuevo.',
          );
        }
      }
    } catch (_) {
      if (_current(requestEpoch, requestGeneration)) {
        uncertainLinks.add(invoice.id);
        repo.recordShareStage('fallo_local_no_clasificado');
        setState(
          () => notice =
              'El enlace pudo haberse creado, pero no se pudo '
              'confirmar. Comprueba el portal antes de solicitar otro.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          actionBusy = false;
          linkBusy = false;
        });
      }
    }
  }

  @override
  void dispose() {
    generation++;
    retryTimer?.cancel();
    api.removeListener(_sessionChanged);
    search.removeListener(_refresh);
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = items.where((invoice) {
      final q = search.text.trim().toLowerCase();
      return q.isEmpty ||
          [
            invoice.ncf,
            invoice.receiver,
            invoice.type,
            invoice.dgiiStatus,
          ].whereType<String>().any((value) => value.toLowerCase().contains(q));
    }).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              onPressed: widget.onNew,
              icon: const Icon(Icons.add),
              label: const Text('Nueva factura'),
            ),
            Text(
              'Historial de facturas',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (detail == null) ...[
          DropdownButtonFormField<String>(
            key: ValueKey(type),
            initialValue: type,
            decoration: const InputDecoration(labelText: 'Tipo de comprobante'),
            items: const [
              DropdownMenuItem(value: null, child: Text('Todos')),
              DropdownMenuItem(value: '31', child: Text('31')),
              DropdownMenuItem(value: '32', child: Text('32')),
              DropdownMenuItem(value: '33', child: Text('33')),
              DropdownMenuItem(value: '34', child: Text('34')),
              DropdownMenuItem(value: '44', child: Text('44')),
              DropdownMenuItem(value: '45', child: Text('45')),
            ],
            onChanged: busy || rateLimited
                ? null
                : (value) {
                    type = value;
                    _load(reset: true);
                  },
          ),
          TextField(
            controller: search,
            decoration: const InputDecoration(
              labelText: 'Buscar en facturas cargadas',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          TextButton.icon(
            onPressed: busy || rateLimited ? null : () => _load(reset: true),
            icon: const Icon(Icons.refresh),
            label: const Text('Actualizar'),
          ),
          TextButton.icon(
            onPressed: busy || rateLimited ? null : _openMap,
            icon: const Icon(Icons.map_outlined),
            label: const Text('Mapa de facturas'),
          ),
          if (mapInvoices != null) ...[
            TextButton(
              onPressed: () => setState(() => mapInvoices = null),
              child: const Text('Cerrar mapa'),
            ),
            if (mapInvoices!.isEmpty)
              const Text('No hay ubicaciones válidas registradas.'),
            if (mapInvoices!.isNotEmpty) _map(mapInvoices!),
          ],
          if (busy) const LinearProgressIndicator(),
          if (!busy && items.isEmpty && error == null)
            const Text('No hay facturas.'),
          if (!busy && visible.isEmpty && items.isNotEmpty)
            const Text('Sin coincidencias en las páginas cargadas.'),
          for (final invoice in visible)
            Card(
              child: ListTile(
                leading: Icon(
                  _stateIcon(invoice.dgiiStatus),
                  color: _stateColor(invoice.dgiiStatus),
                ),
                title: Text(
                  'E${invoice.type} · ${invoice.ncf ?? 'NCF no disponible'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${_receiverLabel(invoice)}\n${invoice.date ?? 'Fecha no disponible'} · ${invoice.dgiiStatus ?? 'Estado no disponible'}',
                ),
                trailing: Text(money(invoice.total)),
                isThreeLine: true,
                onTap: () => _open(invoice),
              ),
            ),
          Text('$total facturas · ${items.length} cargadas'),
          if (items.length < total)
            FilledButton.tonal(
              onPressed: busy || rateLimited ? null : () => _load(reset: false),
              child: const Text('Cargar más'),
            ),
        ] else ...[
          TextButton.icon(
            onPressed: () => setState(() {
              detail = null;
              status = null;
              error = null;
            }),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Volver al historial'),
          ),
          _detailCard(detail!, status),
          if (widget.repository == null)
            InvoiceAttachmentsPanel(
              key: ValueKey('adjuntos-${detail!.id}'),
              invoiceId: detail!.id,
            ),
          if (busy || actionBusy) const LinearProgressIndicator(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: busy || rateLimited ? null : _updateStatus,
                child: const Text('Consultar estado DGII'),
              ),
              OutlinedButton(
                onPressed: actionBusy || rateLimited
                    ? null
                    : () => _pdf(share: false),
                child: const Text('Abrir PDF'),
              ),
              OutlinedButton(
                onPressed: actionBusy || rateLimited
                    ? null
                    : () => _pdf(share: true),
                child: const Text('Compartir PDF'),
              ),
              OutlinedButton(
                onPressed:
                    actionBusy ||
                        busy ||
                        rateLimited ||
                        uncertainLinks.contains(detail!.id)
                    ? null
                    : _shareLink,
                child: Text(
                  linkBusy
                      ? 'Preparando enlace…'
                      : uncertainLinks.contains(detail!.id)
                      ? 'Enlace pendiente de verificación'
                      : createdLinks.containsKey(detail!.id)
                      ? 'Abrir hoja de compartir otra vez'
                      : 'Compartir enlace temporal',
                ),
              ),
            ],
          ),
        ],
        if (error != null)
          Text(
            error!.kind == ApiFailureKind.rateLimited
                ? 'Demasiadas consultas. Espera antes de reintentar.'
                : 'No se pudo completar la consulta. Reintenta.',
          ),
        if (notice != null) Text(notice!),
      ],
    );
  }

  Widget _detailCard(HistoryInvoice invoice, InvoiceStatus? current) {
    final state = current?.dgiiStatus ?? invoice.dgiiStatus;
    final finalState =
        current?.isFinal ?? (state != null && state != 'enviado');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                'E${invoice.type} · ${invoice.ncf ?? 'NCF no disponible'}',
                maxLines: 1,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text('Receptor: ${_receiverLabel(invoice)}'),
            Text('Fecha: ${invoice.date ?? 'No disponible'}'),
            Text('Total: ${money(invoice.total)}'),
            Row(
              children: [
                Icon(_stateIcon(state), color: _stateColor(state)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'DGII: ${current?.name ?? state ?? 'No disponible'}',
                  ),
                ),
              ],
            ),
            Text(finalState ? 'Estado final' : 'Seguimiento pendiente'),
            if (state == 'rechazado')
              Text(
                'Motivo: ${_safeReason(current?.message ?? invoice.dgiiMessage)}',
              ),
            for (final line in invoice.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.description ?? 'Línea',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _lineField('Cantidad', '${line.quantity ?? '—'}'),
                        _lineField('Precio', money(line.unitPrice)),
                        _lineField('Descuento', money(line.discount)),
                        _lineField('ITBIS', money(line.tax)),
                        _lineField('Total línea', money(line.subtotal)),
                      ],
                    ),
                  ],
                ),
              ),
            if (invoice.location == null)
              const Text('Ubicación registrada no disponible.'),
            if (invoice.location != null) _map([invoice]),
          ],
        ),
      ),
    );
  }

  Widget _map(List<HistoryInvoice> invoices) {
    final first = invoices.first.location!;
    return SizedBox(
      height: 260,
      child: FlutterMap(
        options: MapOptions(
          initialCenter: LatLng(first.latitude, first.longitude),
          initialZoom: 15,
          initialCameraFit: invoices.length == 1
              ? null
              : CameraFit.coordinates(
                  coordinates: [
                    for (final invoice in invoices)
                      LatLng(
                        invoice.location!.latitude,
                        invoice.location!.longitude,
                      ),
                  ],
                  padding: const EdgeInsets.all(32),
                ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.dmeshell.facturard',
          ),
          MarkerLayer(
            markers: [
              for (final invoice in invoices)
                Marker(
                  point: LatLng(
                    invoice.location!.latitude,
                    invoice.location!.longitude,
                  ),
                  width: 40,
                  height: 40,
                  child: Tooltip(
                    message: 'E${invoice.type}',
                    child: const Icon(
                      Icons.location_pin,
                      color: Colors.red,
                      size: 36,
                    ),
                  ),
                ),
            ],
          ),
          const Align(
            alignment: Alignment.bottomRight,
            child: ColoredBox(
              color: Colors.white,
              child: Text(
                '© OpenStreetMap contributors · openstreetmap.org/copyright',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lineField(String label, String value) => SizedBox(
    width: 120,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Text(value, softWrap: true),
      ],
    ),
  );
}

String _receiverLabel(HistoryInvoice invoice) => invoice.type == '32'
    ? 'Consumidor final'
    : invoice.receiver ?? 'No disponible';

String _stateLabel(String state) => switch (state) {
  'aceptado' => 'aceptado',
  'aceptado_obs' => 'aceptado con observaciones',
  'rechazado' => 'rechazado',
  _ => 'enviado',
};

IconData _stateIcon(String? state) => switch (state) {
  'aceptado' || 'aceptado_obs' => Icons.check_circle,
  'rechazado' => Icons.cancel,
  _ => Icons.schedule,
};
Color _stateColor(String? state) => switch (state) {
  'aceptado' || 'aceptado_obs' => Colors.green,
  'rechazado' => Colors.red,
  _ => Colors.orange,
};
String _safeReason(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return 'Consulta el motivo en el portal académico.';
  }
  var value = raw.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ');
  value = value.replaceAll(
    RegExp(
      r'https?://\S+|\b[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}\b|\b\d{9,11}\b',
      caseSensitive: false,
    ),
    '[dato oculto]',
  );
  return value.length > 240 ? '${value.substring(0, 240)}…' : value;
}

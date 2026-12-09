import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';
import '../auth/session_controller.dart';
import 'image_selection.dart';

class InvoiceAttachment {
  const InvoiceAttachment(this.id, this.category, this.description);
  final String id, category;
  final String? description;
  factory InvoiceAttachment.fromJson(Object? raw) {
    if (raw is! Map ||
        raw['id'] is! String ||
        (raw['id'] as String).isEmpty ||
        raw['categoria'] is! String ||
        !{'recibo', 'firma', 'foto', 'otro'}.contains(raw['categoria'])) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final description = raw['descripcion'];
    if (description != null && description is! String) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return InvoiceAttachment(
      raw['id'] as String,
      raw['categoria'] as String,
      description as String?,
    );
  }
}

class InvoiceAttachmentRepository {
  const InvoiceAttachmentRepository(this.api, this.images);
  final PrivateApi api;
  final PrivateImageApi images;

  Future<List<InvoiceAttachment>> list(String invoiceId) async {
    final response = await api.requestPrivate(
      method: 'GET',
      path: '/apix/facturas/${Uri.encodeComponent(invoiceId)}/adjuntos',
    );
    if (response['ok'] != true ||
        response['factura_id'] != invoiceId ||
        response['adjuntos'] is! List) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final items = (response['adjuntos'] as List)
        .map(InvoiceAttachment.fromJson)
        .toList();
    if (items.length > 5 ||
        items.map((e) => e.id).toSet().length != items.length) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return items;
  }

  Future<InvoiceAttachment> upload(
    String invoiceId,
    SelectedImage image,
  ) async {
    final response = await images.uploadPrivateImage(
      path: '/apix/facturas/${Uri.encodeComponent(invoiceId)}/adjuntos',
      field: 'archivo',
      bytes: image.bytes,
      mime: image.mime,
      fields: const {'categoria': 'foto'},
    );
    if (response['ok'] != true || response['adjunto'] is! Map) {
      throw const ApiFailure(ApiFailureKind.uncertain);
    }
    try {
      final item = InvoiceAttachment.fromJson(response['adjunto']);
      if (item.category != 'foto') {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      return item;
    } on ApiFailure {
      throw const ApiFailure(ApiFailureKind.uncertain);
    }
  }
}

class InvoiceAttachmentsPanel extends StatefulWidget {
  const InvoiceAttachmentsPanel({
    super.key,
    required this.invoiceId,
    this.repository,
    this.selection,
  });
  final String invoiceId;
  final InvoiceAttachmentRepository? repository;
  final ImageSelection? selection;
  @override
  State<InvoiceAttachmentsPanel> createState() =>
      _InvoiceAttachmentsPanelState();
}

class _InvoiceAttachmentsPanelState extends State<InvoiceAttachmentsPanel> {
  late PrivateApi api;
  late InvoiceAttachmentRepository repository;
  late ImageSelection selection;
  List<InvoiceAttachment>? items;
  SelectedImage? selected;
  bool busy = false, uncertain = false;
  String? message;
  int epoch = 0, generation = 0;

  @override
  void initState() {
    super.initState();
    api = context.read<PrivateApi>();
    repository =
        widget.repository ??
        InvoiceAttachmentRepository(api, context.read<SessionController>());
    selection = widget.selection ?? DeviceImageSelection();
    epoch = api.sessionEpoch;
    api.addListener(_sessionChanged);
    _load();
  }

  bool _current(int e, int g) =>
      mounted &&
      api.canAccessPrivateArea &&
      api.sessionEpoch == e &&
      generation == g;

  void _sessionChanged() {
    if (api.canAccessPrivateArea && api.sessionEpoch == epoch) return;
    generation++;
    if (mounted) {
      setState(() {
        items = null;
        selected = null;
        message = null;
        busy = false;
      });
    }
  }

  Future<void> _load() async {
    if (busy || !api.canAccessPrivateArea) return;
    final e = api.sessionEpoch, g = ++generation;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final result = await repository.list(widget.invoiceId);
      if (_current(e, g)) {
        setState(() {
          items = result;
          uncertain = false;
        });
      }
    } on ApiFailure catch (error) {
      if (_current(e, g)) {
        setState(
          () => message = error.kind == ApiFailureKind.rateLimited
              ? 'Demasiadas consultas. Espera antes de actualizar adjuntos.'
              : 'No se pudieron consultar los adjuntos.',
        );
      }
    } finally {
      if (_current(e, g)) setState(() => busy = false);
    }
  }

  Future<void> _pick(ImageSource source) async {
    if (busy || uncertain || (items?.length ?? 5) >= 5) return;
    final e = api.sessionEpoch, g = ++generation;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final image = await selection.pick(source);
      if (_current(e, g)) {
        setState(() {
          selected = image;
          if (image == null) message = 'Selección cancelada.';
        });
      }
    } on ApiFailure {
      if (_current(e, g)) {
        setState(
          () =>
              message = 'Imagen no válida: usa JPG, PNG o WebP de hasta 6 MB.',
        );
      }
    } catch (_) {
      if (_current(e, g)) {
        setState(() => message = 'No se pudo seleccionar la imagen.');
      }
    } finally {
      if (_current(e, g)) setState(() => busy = false);
    }
  }

  Future<void> _upload() async {
    final image = selected;
    if (busy || uncertain || image == null || (items?.length ?? 5) >= 5) return;
    final e = api.sessionEpoch, g = ++generation;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await repository.upload(widget.invoiceId, image);
      if (!_current(e, g)) return;
      setState(() {
        selected = null;
        message = 'Adjunto guardado.';
      });
      final updated = await repository.list(widget.invoiceId);
      if (_current(e, g)) setState(() => items = updated);
    } on ApiFailure catch (error) {
      if (!_current(e, g)) return;
      setState(() {
        if (error.kind == ApiFailureKind.uncertain ||
            error.kind == ApiFailureKind.conflict) {
          uncertain = true;
        }
        if (error.kind == ApiFailureKind.conflict || error.statusCode == 413) {
          selected = null;
        }
        message = switch (error.kind) {
          ApiFailureKind.conflict => 'La factura ya tiene cinco adjuntos.',
          ApiFailureKind.rateLimited =>
            'Demasiadas solicitudes. Espera antes de consultar adjuntos.',
          ApiFailureKind.uncertain => 'El envío pudo completarse. Consulta los adjuntos antes de repetirlo.',
          _ when error.statusCode == 413 =>
            'La imagen supera el máximo de 6 MB.',
          _ => 'No se pudo guardar el adjunto.',
        };
      });
    } finally {
      if (_current(e, g)) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    generation++;
    api.removeListener(_sessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fotografías adjuntas',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (busy) const LinearProgressIndicator(),
          if (items != null) Text('${items!.length} de 5 adjuntos'),
          if (items != null)
            for (final item in items!)
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(item.category),
                subtitle: item.description == null
                    ? null
                    : Text(item.description!),
              ),
          if (items == null)
            TextButton(
              onPressed: busy ? null : _load,
              child: const Text('Consultar adjuntos'),
            ),
          if (items != null && items!.length < 5 && !uncertain)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: busy ? null : () => _pick(ImageSource.camera),
                  child: const Text('Cámara'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : () => _pick(ImageSource.gallery),
                  child: const Text('Galería'),
                ),
              ],
            ),
          if (selected != null && !uncertain) ...[
            const Text('Vista previa del adjunto'),
            Image.memory(selected!.bytes, height: 120, fit: BoxFit.contain),
            FilledButton(
              onPressed: busy ? null : _upload,
              child: const Text('Confirmar adjunto'),
            ),
            TextButton(
              onPressed: busy ? null : () => setState(() => selected = null),
              child: const Text('Descartar'),
            ),
          ],
          if (uncertain)
            TextButton(
              onPressed: busy ? null : _load,
              child: const Text('Verificar adjuntos'),
            ),
          if (message != null) Text(message!),
        ],
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';
import '../auth/session_controller.dart';
import 'image_selection.dart';
import 'photo_repository.dart';

class ProfilePhotoPanel extends StatefulWidget {
  const ProfilePhotoPanel({super.key, this.selection, this.repository});
  final ImageSelection? selection;
  final ProfilePhotoRepository? repository;
  @override
  State<ProfilePhotoPanel> createState() => _ProfilePhotoPanelState();
}

class _ProfilePhotoPanelState extends State<ProfilePhotoPanel>
    with WidgetsBindingObserver {
  late PrivateApi api;
  late ImageSelection selection;
  late ProfilePhotoRepository repository;
  SelectedImage? selected;
  String? message;
  bool busy = false;
  int epoch = 0, generation = 0;

  @override
  void initState() {
    super.initState();
    api = context.read<PrivateApi>();
    selection = widget.selection ?? DeviceImageSelection();
    repository =
        widget.repository ??
        ProfilePhotoRepository(context.read<SessionController>());
    epoch = api.sessionEpoch;
    api.addListener(_sessionChanged);
    WidgetsBinding.instance.addObserver(this);
    _recover();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && selected == null && !busy) {
      _recover();
    }
  }

  bool _current(int e, int g) =>
      mounted &&
      api.canAccessPrivateArea &&
      api.sessionEpoch == e &&
      generation == g;

  void _sessionChanged() {
    if (api.canAccessPrivateArea && epoch == api.sessionEpoch) return;
    generation++;
    if (mounted) {
      setState(() {
        selected = null;
        busy = false;
        message = null;
      });
    }
  }

  Future<void> _recover() async {
    final e = api.sessionEpoch, g = ++generation;
    try {
      final image = await selection.recover();
      if (_current(e, g) && image != null) setState(() => selected = image);
    } catch (_) {
      if (_current(e, g)) {
        setState(
          () => message = 'No se pudo recuperar la imagen seleccionada.',
        );
      }
    }
  }

  Future<void> _pick(ImageSource source) async {
    if (busy || !api.canAccessPrivateArea) return;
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
    if (busy || image == null || !api.canAccessPrivateArea) return;
    final e = api.sessionEpoch, g = ++generation;
    final session = context.read<SessionController>();
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final url = await repository.upload(image);
      if (!_current(e, g)) return;
      session.updateProfilePhoto(url);
      setState(() {
        selected = null;
        message = 'Foto de perfil actualizada.';
      });
    } on ApiFailure catch (error) {
      if (_current(e, g)) {
        setState(
          () => message = error.kind == ApiFailureKind.uncertain
              ? 'El resultado del envío es incierto. Consulta tu perfil antes de repetirlo.'
              : 'No se pudo guardar la foto de perfil.',
        );
      }
    } finally {
      if (_current(e, g)) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    generation++;
    WidgetsBinding.instance.removeObserver(this);
    api.removeListener(_sessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = context.watch<SessionController>().user?['foto_url'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (current is String && isOfficialPublicImageUrl(current))
          CircleAvatar(radius: 36, backgroundImage: NetworkImage(current))
        else
          const CircleAvatar(radius: 36, child: Icon(Icons.person)),
        const SizedBox(height: 8),
        const Text('Foto de perfil'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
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
        if (selected != null) ...[
          const Text('Vista previa'),
          Image.memory(selected!.bytes, height: 120, fit: BoxFit.contain),
          FilledButton(
            onPressed: busy ? null : _upload,
            child: const Text('Confirmar subida'),
          ),
          TextButton(
            onPressed: busy ? null : () => setState(() => selected = null),
            child: const Text('Descartar'),
          ),
        ],
        if (busy) const LinearProgressIndicator(),
        if (message != null) Text(message!),
      ],
    );
  }
}

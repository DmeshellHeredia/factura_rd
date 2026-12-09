import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../../core/api/api_failure.dart';

const maxImageBytes = 6 * 1024 * 1024;

class SelectedImage {
  const SelectedImage(this.bytes, this.mime);
  final Uint8List bytes;
  final String mime;
}

abstract interface class ImageSelection {
  Future<SelectedImage?> pick(ImageSource source);
  Future<SelectedImage?> recover();
}

class DeviceImageSelection implements ImageSelection {
  DeviceImageSelection([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();
  final ImagePicker _picker;

  @override
  Future<SelectedImage?> pick(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    return file == null ? null : _validate(file);
  }

  @override
  Future<SelectedImage?> recover() async {
    final response = await _picker.retrieveLostData();
    if (response.isEmpty) return null;
    if (response.exception != null) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final file = response.file;
    return file == null ? null : _validate(file);
  }

  static Future<SelectedImage> _validate(XFile file) async {
    final length = await file.length();
    if (length == 0 || length > maxImageBytes) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    final bytes = await file.readAsBytes();
    return validateBytes(bytes);
  }

  static SelectedImage validateBytes(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxImageBytes) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    final jpeg =
        bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff;
    final png =
        bytes.length >= 8 &&
        [
          137,
          80,
          78,
          71,
          13,
          10,
          26,
          10,
        ].asMap().entries.every((e) => bytes[e.key] == e.value);
    final webp =
        bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
    final mime = jpeg
        ? 'image/jpeg'
        : png
        ? 'image/png'
        : webp
        ? 'image/webp'
        : null;
    if (mime == null) throw const ApiFailure(ApiFailureKind.invalidRequest);
    return SelectedImage(bytes, mime);
  }
}

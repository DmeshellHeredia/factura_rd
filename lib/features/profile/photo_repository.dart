import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';
import 'image_selection.dart';

class ProfilePhotoRepository {
  const ProfilePhotoRepository(this.api);
  final PrivateImageApi api;

  Future<String> upload(SelectedImage image) async {
    final response = await api.uploadPrivateImage(
      path: '/apix/auth/me/foto',
      field: 'foto',
      bytes: image.bytes,
      mime: image.mime,
    );
    final url = response['foto_url'];
    if (url is! String || !isOfficialPublicImageUrl(url)) {
      throw const ApiFailure(ApiFailureKind.uncertain);
    }
    return url;
  }
}

bool isOfficialPublicImageUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host == 'factura.ia3x.com' &&
      uri.authority == 'factura.ia3x.com' &&
      !uri.hasPort &&
      uri.path.startsWith('/apix/archivos/') &&
      uri.pathSegments.length == 3 &&
      uri.pathSegments.last.isNotEmpty &&
      !RegExp(r'[\s\x00-\x1f\x7f\\%]').hasMatch(value) &&
      uri.userInfo.isEmpty &&
      uri.query.isEmpty &&
      uri.fragment.isEmpty;
}

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

// Images jointes à une publication : sélection (galerie, appareil photo) et
// contrôle avant envoi, selon les limites du backend (apps/storage/constants.py).

/// Limites du backend pour l'envoi présigné d'une image.
abstract final class PostImageRules {
  /// `MAX_IMAGES_PER_POST`.
  static const maxCount = 4;

  /// `MAX_IMAGE_BYTES` : 500 Ko par image.
  static const maxBytes = 500 * 1024;

  /// Redimensionnement et compression demandés au sélecteur (mobile, web) :
  /// une photo de téléphone passe ainsi le plus souvent sous 500 Ko.
  static const maxDimension = 1600.0;
  static const quality = 80;
}

/// Image choisie, prête à être contrôlée puis envoyée.
class PickedImage {
  const PickedImage({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// Type d'image d'après sa signature, sinon null : le type annoncé par la
/// plateforme manque souvent sur mobile. JPEG, PNG et WebP seulement (le
/// backend accepte aussi GIF, que le redimensionnement ne garderait pas animé).
String? sniffImageType(Uint8List b) {
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return 'image/jpeg';
  if (b.length >= 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47 &&
      b[4] == 0x0D &&
      b[5] == 0x0A &&
      b[6] == 0x1A &&
      b[7] == 0x0A) {
    return 'image/png';
  }
  if (b.length >= 12 &&
      String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' &&
      String.fromCharCodes(b.sublist(8, 12)) == 'WEBP') {
    return 'image/webp';
  }
  return null;
}

/// Motif de refus d'une image, en clair ; null si elle est acceptée.
String? rejectReason(PickedImage image) {
  if (sniffImageType(image.bytes) == null) {
    return '« ${image.name} » n\'est pas au format JPEG, PNG ou WebP.';
  }
  if (image.bytes.length > PostImageRules.maxBytes) {
    final ko = (image.bytes.length / 1024).ceil();
    return '« ${image.name} » pèse $ko Ko : 500 Ko au maximum par image.';
  }
  return null;
}

/// Source de photos de la rédaction ; remplacée dans les tests.
abstract class PostImagePicker {
  /// Appareil photo proposé (Android, iOS) en plus de la galerie.
  bool get hasCamera;

  /// Galerie : jusqu'à [limit] images.
  Future<List<PickedImage>> pickFromGallery({required int limit});

  /// Une photo prise avec l'appareil, ou null si l'utilisateur annule.
  Future<PickedImage?> takePhoto();
}

/// Sélection par `image_picker` : photothèque système sur mobile, sélecteur
/// de fichiers sur le web.
class SystemPostImagePicker implements PostImagePicker {
  SystemPostImagePicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  bool get hasCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<List<PickedImage>> pickFromGallery({required int limit}) async {
    const max = PostImageRules.maxDimension;
    const quality = PostImageRules.quality;
    // `pickMultiImage` exige une limite d'au moins 2.
    final files =
        limit < 2
            ? [
              if (await _picker.pickImage(
                    source: ImageSource.gallery,
                    maxWidth: max,
                    maxHeight: max,
                    imageQuality: quality,
                  )
                  case final f?)
                f,
            ]
            : await _picker.pickMultiImage(
              maxWidth: max,
              maxHeight: max,
              imageQuality: quality,
              limit: limit,
            );
    return [for (final f in files.take(limit)) await _read(f)];
  }

  @override
  Future<PickedImage?> takePhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: PostImageRules.maxDimension,
      maxHeight: PostImageRules.maxDimension,
      imageQuality: PostImageRules.quality,
    );
    return file == null ? null : _read(file);
  }

  static Future<PickedImage> _read(XFile f) async =>
      PickedImage(bytes: await f.readAsBytes(), name: f.name);
}

final postImagePickerProvider = Provider<PostImagePicker>((ref) => SystemPostImagePicker());

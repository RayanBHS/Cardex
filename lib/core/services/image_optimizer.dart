import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

/// Parametres d'encodage transmis a l'isolate de travail.
class EncodeRequest {
  final Uint8List bytes;
  final int maxDimension;
  final int quality;

  const EncodeRequest(this.bytes, this.maxDimension, this.quality);
}

/// Redimensionne et reencode l'image en JPEG. Execute dans un isolate via
/// [compute] : le decodage et l'encodage d'une photo pleine resolution sont
/// trop lents pour le thread UI.
///
/// Point d'entree de l'isolate, donc obligatoirement une fonction de premier
/// niveau. Publique et pure, elle est directement couverte par les tests.
Uint8List? resizeAndEncodeJpeg(EncodeRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) return null;

  var image = decoded;
  final largestSide = image.width > image.height ? image.width : image.height;
  if (largestSide > request.maxDimension) {
    // copyResize conserve le ratio quand une seule dimension est fournie.
    image = image.width >= image.height
        ? img.copyResize(image, width: request.maxDimension)
        : img.copyResize(image, height: request.maxDimension);
  }

  return img.encodeJpg(image, quality: request.quality);
}

/// Service d'optimisation des images avant envoi aux APIs de vision.
class ImageOptimizer {
  ImageOptimizer._();

  /// Redimensionne l'image a [maxDimension] pixels sur son plus grand cote et
  /// la reencode en JPEG.
  ///
  /// L'image est **toujours** reencodee, meme quand elle est deja petite : cela
  /// garantit que le fichier renvoye est un vrai JPEG, et non un PNG portant une
  /// extension `.jpg` — les APIs de vision rejettent un type MIME qui ne
  /// correspond pas aux octets envoyes. Le JPEG est aussi bien plus leger que le
  /// PNG produit par `dart:ui`, ce qui reduit la bande passante et le cout en
  /// tokens de chaque analyse.
  ///
  /// En cas d'echec — format non decodable comme le HEIC, fichier vide, erreur
  /// disque — le fichier d'origine est renvoye tel quel. Les appelants ne
  /// doivent donc jamais presumer du type MIME : utiliser `sniffImageMimeType`
  /// sur les octets reellement envoyes.
  static Future<File> optimizeForAi(
    File originalFile, {
    int maxDimension = 1080,
    int quality = 85,
  }) async {
    try {
      if (Platform.isAndroid) {
        final dir = await getTemporaryDirectory();
        final target = File(path.join(
            dir.path, 'ai_opt_${DateTime.now().microsecondsSinceEpoch}.jpg'));
        await const MethodChannel('cardex/thumbnails')
            .invokeMethod<String>('optimize', {
          'source': originalFile.path,
          'target': target.path,
          'maxDimension': maxDimension,
          'quality': quality,
        });
        return target;
      }
      final bytes = await originalFile.readAsBytes();
      if (bytes.isEmpty) return originalFile;

      final jpegBytes = await compute(
        resizeAndEncodeJpeg,
        EncodeRequest(bytes, maxDimension, quality),
      );
      if (jpegBytes == null || jpegBytes.isEmpty) return originalFile;

      final tempDir = await getTemporaryDirectory();
      final targetPath = path.join(
        tempDir.path,
        'ai_opt_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );

      final optimizedFile = File(targetPath);
      await optimizedFile.writeAsBytes(jpegBytes);
      return optimizedFile;
    } catch (_) {
      return originalFile;
    }
  }
}

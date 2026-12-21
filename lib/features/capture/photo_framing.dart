import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/services.dart';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// Formats de cadrage proposes par l'appareil photo.
enum PhotoFormat {
  /// Format natif des capteurs de telephone : aucune perte.
  portrait34('3:4', 3, 4),
  tall916('9:16', 9, 16),
  square('1:1', 1, 1);

  const PhotoFormat(this.label, this._width, this._height);

  final String label;
  final int _width, _height;

  /// Largeur / hauteur, en portrait.
  double get ratio => _width / _height;

  (int, int) units({required bool landscape}) =>
      landscape ? (_height, _width) : (_width, _height);
}

class FrameRequest {
  final Uint8List bytes;
  final PhotoFormat format;
  final bool landscape;
  final int quality;

  const FrameRequest(this.bytes, this.format,
      {this.landscape = false, this.quality = 92});
}

/// Recadre au centre la photo au format demande, apres avoir applique son
/// orientation EXIF. Point d'entree d'isolate : fonction pure de premier niveau.
Uint8List? frameJpeg(FrameRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) return null;
  final image = img.bakeOrientation(decoded);

  final (widthUnits, heightUnits) =
      request.format.units(landscape: request.landscape);
  final scale =
      math.min(image.width ~/ widthUnits, image.height ~/ heightUnits);
  if (scale == 0) return null;
  final w = scale * widthUnits;
  final h = scale * heightUnits;
  if (w == image.width && h == image.height) {
    return img.encodeJpg(image, quality: request.quality);
  }
  final cropped = img.copyCrop(
    image,
    x: (image.width - w) ~/ 2,
    y: (image.height - h) ~/ 2,
    width: w,
    height: h,
  );
  return img.encodeJpg(cropped, quality: request.quality);
}

/// La photo enregistree correspond a ce que montrait le viseur : avant, le
/// choix 9:16 ou 1:1 ne changeait que l'apercu et la photo restait en 3:4.
class PhotoFraming {
  PhotoFraming._();

  static Future<File> apply(File photo, PhotoFormat format,
      {bool landscape = false}) async {
    if (Platform.isAndroid) {
      final (widthUnits, heightUnits) = format.units(landscape: landscape);
      final result = await const MethodChannel('cardex/thumbnails')
          .invokeMethod<String>('frame', {
        'source': photo.path,
        'widthUnits': widthUnits,
        'heightUnits': heightUnits,
      });
      if (result != null) return File(result);
    }
    final bytes = await photo.readAsBytes();
    final framed = await compute(
        frameJpeg, FrameRequest(bytes, format, landscape: landscape));
    if (framed == null) throw StateError('Impossible de recadrer la photo');
    final dir = await getTemporaryDirectory();
    final out = File(path.join(
        dir.path, 'framed_${DateTime.now().millisecondsSinceEpoch}.jpg'));
    await out.writeAsBytes(framed);
    return out;
  }
}

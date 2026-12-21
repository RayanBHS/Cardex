import 'dart:typed_data';
import 'package:image/image.dart' as img;

Uint8List privateShareJpeg(Uint8List bytes) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    throw const FormatException('Image illisible');
  }
  if (decoded == null) {
    throw const FormatException(
        'Format non pris en charge pour le partage privé');
  }
  final oriented = img.bakeOrientation(decoded);
  final clean =
      img.Image(width: oriented.width, height: oriented.height, numChannels: 3);
  img.compositeImage(clean, oriented);
  return img.encodeJpg(clean, quality: 92);
}

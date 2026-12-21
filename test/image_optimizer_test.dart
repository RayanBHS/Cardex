import 'dart:typed_data';

import 'package:cardex/core/services/image_mime.dart';
import 'package:cardex/core/services/image_optimizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Construit une image de test aux dimensions demandees, encodee en PNG.
Uint8List _pngOfSize(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(200, 30, 40));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('sniffImageMimeType', () {
    test('reconnait un JPEG', () {
      final image = img.Image(width: 4, height: 4);
      final jpeg = Uint8List.fromList(img.encodeJpg(image));
      expect(sniffImageMimeType(jpeg), 'image/jpeg');
    });

    test('reconnait un PNG', () {
      expect(sniffImageMimeType(_pngOfSize(4, 4)), 'image/png');
    });

    test('reconnait un GIF', () {
      final image = img.Image(width: 4, height: 4);
      final gif = Uint8List.fromList(img.encodeGif(image));
      expect(sniffImageMimeType(gif), 'image/gif');
    });

    test('retombe sur image/jpeg pour des octets inconnus', () {
      expect(sniffImageMimeType(Uint8List.fromList([0, 1, 2, 3])), 'image/jpeg');
    });

    test('ne deborde pas sur un buffer trop court', () {
      expect(sniffImageMimeType(Uint8List(0)), 'image/jpeg');
      expect(sniffImageMimeType(Uint8List.fromList([0xFF])), 'image/jpeg');
    });
  });

  group('resizeAndEncodeJpeg', () {
    test('convertit un PNG en JPEG reel (regression C6)', () {
      final png = _pngOfSize(50, 50);
      expect(sniffImageMimeType(png), 'image/png');

      final out = resizeAndEncodeJpeg(EncodeRequest(png, 1080, 85));

      expect(out, isNotNull);
      // Le coeur du correctif : les octets renvoyes sont bien du JPEG, donc le
      // type MIME declare a l'API correspondra au contenu envoye.
      expect(sniffImageMimeType(out!), 'image/jpeg');
    });

    test('reduit le plus grand cote a maxDimension en gardant le ratio', () {
      final png = _pngOfSize(4000, 2000);
      final out = resizeAndEncodeJpeg(EncodeRequest(png, 1080, 85));

      final decoded = img.decodeImage(out!)!;
      expect(decoded.width, 1080);
      expect(decoded.height, 540);
    });

    test('gere aussi le cas portrait', () {
      final png = _pngOfSize(2000, 4000);
      final out = resizeAndEncodeJpeg(EncodeRequest(png, 1080, 85));

      final decoded = img.decodeImage(out!)!;
      expect(decoded.height, 1080);
      expect(decoded.width, 540);
    });

    test('n agrandit pas une image deja plus petite', () {
      final png = _pngOfSize(300, 200);
      final out = resizeAndEncodeJpeg(EncodeRequest(png, 1080, 85));

      final decoded = img.decodeImage(out!)!;
      expect(decoded.width, 300);
      expect(decoded.height, 200);
    });

    test('produit un fichier bien plus leger que le PNG de l ancien chemin', () {
      // Contenu photographique : degrade doux + bruit. Une image parfaitement
      // reguliere ne convient pas ici — PNG la compresse mieux que JPEG, ce qui
      // ne dit rien du comportement sur une vraie photo de voiture.
      final image = img.Image(width: 3000, height: 2000);
      var seed = 12345;
      int nextNoise() {
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
        return (seed >> 16) % 60;
      }

      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final base = (x * 255) ~/ image.width;
          image.setPixelRgb(
            x,
            y,
            (base + nextNoise()).clamp(0, 255),
            (200 - base ~/ 2 + nextNoise()).clamp(0, 255),
            (base ~/ 3 + nextNoise()).clamp(0, 255),
          );
        }
      }
      final source = Uint8List.fromList(img.encodePng(image));

      final jpeg = resizeAndEncodeJpeg(EncodeRequest(source, 1080, 85))!;

      // Ancien chemin : meme redimensionnement, mais encodage PNG par dart:ui.
      final resized = img.copyResize(image, width: 1080);
      final oldPathPng = Uint8List.fromList(img.encodePng(resized));

      expect(jpeg.lengthInBytes, lessThan(oldPathPng.lengthInBytes ~/ 2),
          reason: 'le JPEG doit peser bien moins que le PNG que produisait dart:ui');
    });

    test('renvoie null sur des octets non decodables', () {
      final garbage = Uint8List.fromList(List<int>.filled(64, 0x7F));
      expect(resizeAndEncodeJpeg(EncodeRequest(garbage, 1080, 85)), isNull);
    });
  });
}

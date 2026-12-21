import 'dart:typed_data';
import 'dart:ui';

import 'package:cardex/features/validation/crop_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Le recadrage doit produire exactement ce que montrait le studio :
/// rotation dans le sens de l'apercu (RotatedBox, sens horaire), puis miroir,
/// puis la zone choisie.
void main() {
  // 40 x 20 : moitie gauche rouge, moitie droite bleue.
  Uint8List source() {
    final image = img.Image(width: 40, height: 20);
    for (var y = 0; y < 20; y++) {
      for (var x = 0; x < 40; x++) {
        image.setPixelRgb(x, y, x < 20 ? 255 : 0, 0, x < 20 ? 0 : 255);
      }
    }
    return img.encodePng(image);
  }

  img.Image bake(int turns, bool flipped, Rect rect) =>
      img.decodeJpg(bakeCrop(CropRequest(source(), turns, flipped, rect))!)!;

  bool isRed(img.Pixel p) => p.r > 150 && p.b < 100;
  bool isBlue(img.Pixel p) => p.b > 150 && p.r < 100;

  const full = Rect.fromLTWH(0, 0, 1, 1);

  test('sans retouche, la photo est intacte', () {
    final out = bake(0, false, full);
    expect([out.width, out.height], [40, 20]);
    expect(isRed(out.getPixel(5, 10)), isTrue);
    expect(isBlue(out.getPixel(35, 10)), isTrue);
  });

  test('la zone choisie est celle qui est gardee', () {
    final out = bake(0, false, const Rect.fromLTWH(0.5, 0, 0.5, 1));
    expect([out.width, out.height], [20, 20]);
    expect(isBlue(out.getPixel(10, 10)), isTrue);
  });

  test('un quart de tour horaire met la gauche en haut, comme RotatedBox', () {
    final out = bake(1, false, full);
    expect([out.width, out.height], [20, 40]);
    expect(isRed(out.getPixel(10, 5)), isTrue);
    expect(isBlue(out.getPixel(10, 35)), isTrue);
  });

  test('le miroir echange gauche et droite', () {
    final out = bake(0, true, const Rect.fromLTWH(0, 0, 0.5, 1));
    expect(isBlue(out.getPixel(10, 10)), isTrue);
  });
}

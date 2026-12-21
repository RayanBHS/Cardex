import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:cardex/core/services/private_share.dart';

void main() {
  test('partage réencode les pixels sans données EXIF', () {
    final source = img.Image(width: 24, height: 16);
    source.exif.imageIfd['ImageDescription'] = 'private-location';
    final input = img.encodeJpg(source);
    expect(img.decodeJpg(input)!.exif.imageIfd['ImageDescription'], isNotNull);
    final output = img.decodeJpg(privateShareJpeg(Uint8List.fromList(input)))!;
    expect(output.width, 24);
    expect(output.height, 16);
    expect(output.exif.imageIfd['ImageDescription'], isNull);
  });
  test('format illisible refuse le partage plutôt que transmettre l’original',
      () {
    expect(() => privateShareJpeg(Uint8List.fromList([1, 2, 3])),
        throwsFormatException);
  });
}

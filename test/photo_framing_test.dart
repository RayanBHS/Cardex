import 'dart:typed_data';

import 'package:cardex/features/capture/photo_framing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Le format choisi dans le viseur doit etre celui de la photo enregistree.
void main() {
  img.Image decode(Uint8List bytes) => img.decodeJpg(bytes)!;

  final portrait = img.encodeJpg(img.Image(width: 300, height: 400));

  test('1:1 recadre au centre une photo 3:4', () {
    final out = decode(frameJpeg(FrameRequest(portrait, PhotoFormat.square))!);
    expect(out.width, 300);
    expect(out.height, 300);
  });

  test('9:16 recadre en largeur', () {
    final out = decode(frameJpeg(FrameRequest(portrait, PhotoFormat.tall916))!);
    expect(out.height, 400);
    expect(out.width, 225);
  });

  test('3:4 garde la photo entiere', () {
    final out =
        decode(frameJpeg(FrameRequest(portrait, PhotoFormat.portrait34))!);
    expect(out.width, 300);
    expect(out.height, 400);
  });

  test('des octets illisibles ne plantent pas', () {
    expect(frameJpeg(FrameRequest(portrait.sublist(0, 10), PhotoFormat.square)),
        isNull);
  });

  test('landscape 16:9 crops a landscape photo without turning it portrait',
      () {
    final landscape = img.encodeJpg(img.Image(width: 400, height: 300));
    final out = decode(frameJpeg(
        FrameRequest(landscape, PhotoFormat.tall916, landscape: true))!);
    expect(out.width, 400);
    expect(out.height, 225);
  });
}

import 'dart:io';
import 'package:cardex/features/capture/android_photo_camera.dart';
import 'package:cardex/features/capture/photo_framing.dart';
import 'package:cardex/features/validation/crop_studio.dart';
import 'package:cardex/core/services/image_optimizer.dart';
import 'package:cardex/core/services/photo_dimensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:image/image.dart' as img;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native Camera2 preview, JPEG, frame and reopen', (tester) async {
    final lenses = await AndroidPhotoController.discover();
    expect(lenses, isNotEmpty);
    final lens = lenses.firstWhere((l) => !l.front);
    final controller = AndroidPhotoController(lens, lens.captureModes.first);
    await controller.initialize();
    expect(controller.value.isInitialized, isTrue);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body:
                NativePhotoPreview(controller: controller, landscape: false))));
    await tester.pump(const Duration(milliseconds: 500));
    await controller.setZoomLevel(1);
    final photo = await controller.takePicture();
    final bytes = await File(photo.path).readAsBytes();
    final decoded = img.decodeJpg(bytes)!;
    expect(decoded.width * decoded.height,
        lens.captureModes.first.width * lens.captureModes.first.height);
    final optimized =
        await ImageOptimizer.optimizeForAi(File(photo.path), maxDimension: 512);
    final optimizedSize = await readPhotoDimensions(optimized);
    expect(optimizedSize.longestSide, lessThanOrEqualTo(512));
    expect(await File(photo.path).readAsBytes(), bytes);
    final framed =
        await PhotoFraming.apply(File(photo.path), PhotoFormat.square);
    final square = img.decodeJpg(await framed.readAsBytes())!;
    expect(square.width, square.height);
    final fixture = img.Image(width: 320, height: 240);
    fixture.exif.exifIfd[0x8827] = img.IfdValueShort(200); // ISO
    fixture.exif.exifIfd[0x920a] =
        img.IfdValueRational(186, 10); // Focal length
    fixture.exif.exifIfd[0xa002] = img.IfdValueLong(320); // Original width
    fixture.exif.exifIfd[0xa003] = img.IfdValueLong(240); // Original height
    img.fillRect(fixture,
        x1: 0, y1: 0, x2: 159, y2: 239, color: img.ColorRgb8(240, 20, 20));
    img.fillRect(fixture,
        x1: 160, y1: 0, x2: 319, y2: 239, color: img.ColorRgb8(20, 20, 240));
    final fixtureFile =
        File('${File(photo.path).parent.path}/cardex_photo_fixture.jpg');
    final fixtureBytes = img.encodeJpg(fixture);
    await fixtureFile.writeAsBytes(fixtureBytes);
    const rect = Rect.fromLTWH(.0, .0, 1, .5);
    final reference =
        img.decodeJpg(bakeCrop(CropRequest(fixtureBytes, 1, true, rect))!)!;
    final editedPath = await const MethodChannel('cardex/thumbnails')
        .invokeMethod<String>('edit', {
      'source': fixtureFile.path,
      'turns': 1,
      'flipped': true,
      'left': rect.left,
      'top': rect.top,
      'width': rect.width,
      'height': rect.height,
    });
    final edited = img.decodeJpg(await File(editedPath!).readAsBytes())!;
    expect(edited.width, reference.width);
    expect(edited.height, reference.height);
    final metadata = edited.exif.exifIfd;
    expect(metadata[0x8827]?.toInt(), 200);
    expect(metadata[0x920a]?.toDouble(), closeTo(18.6, .01));
    expect(metadata[0xa002]?.toInt(), edited.width);
    expect(metadata[0xa003]?.toInt(), edited.height);
    final pixel = edited.getPixel(edited.width ~/ 2, edited.height ~/ 2);
    final expected =
        reference.getPixel(reference.width ~/ 2, reference.height ~/ 2);
    expect((pixel.r - expected.r).abs(), lessThan(15));
    expect((pixel.b - expected.b).abs(), lessThan(15));
    final landscape = await PhotoFraming.apply(fixtureFile, PhotoFormat.tall916,
        landscape: true);
    expect(await readPhotoDimensions(landscape), const Size(320, 180));
    fixture.exif.imageIfd.orientation = 6;
    await fixtureFile.writeAsBytes(img.encodeJpg(fixture));
    final portrait = await PhotoFraming.apply(fixtureFile, PhotoFormat.tall916);
    expect(await readPhotoDimensions(portrait), const Size(180, 320));
    await tester.pumpWidget(const SizedBox());
    await controller.dispose();
    final reopened = AndroidPhotoController(lens, lens.captureModes.first);
    await reopened.initialize();
    expect(reopened.value.isInitialized, isTrue);
    await reopened.dispose();
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  });
}

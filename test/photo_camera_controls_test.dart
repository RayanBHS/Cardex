import 'dart:async';
import 'package:cardex/features/capture/android_photo_camera.dart';
import 'package:cardex/features/capture/capture_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> fixtureLens(String id, double base,
        {bool highResolution = false}) =>
    {
      'id': id,
      'openId': '0',
      'physicalId': id,
      'front': false,
      'orientation': 90,
      'baseZoom': base,
      'maxZoom': 10.0,
      'sizes': [
        {'width': 4000, 'height': 3000, 'maximumPixelMode': false},
        if (highResolution) ...[
          {'width': 8160, 'height': 6120, 'maximumPixelMode': false},
          {'width': 16320, 'height': 12240, 'maximumPixelMode': true},
        ],
      ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  var rejectHighResolution = false;
  Completer<void>? openGate;
  var displayRotation = 0;
  var catalog = <Map<String, Object?>>[];
  var rejectTelephoto = false;
  var nextTexture = 0;
  setUp(() {
    calls.clear();
    rejectHighResolution = false;
    openGate = null;
    displayRotation = 0;
    rejectTelephoto = false;
    nextTexture = 0;
    catalog = [
      fixtureLens('wide', 1),
      fixtureLens('tele3', 3),
      fixtureLens('tele5', 5)
    ];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidPhotoController.channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'catalog':
          return catalog;
        case 'open':
          await openGate?.future;
          if ((rejectHighResolution &&
                  call.arguments['maximumPixelMode'] == true) ||
              (rejectTelephoto && call.arguments['physicalId'] == 'tele5')) {
            throw PlatformException(
                code: 'unavailable', message: 'Unsupported combination');
          }
          return {
            'texture': ++nextTexture,
            'previewWidth': 1440,
            'previewHeight': 1080,
            'minExposure': -2.0,
            'maxExposure': 2.0,
            'focusSupported': true,
            'exposureSupported': true
          };
        case 'rotation':
          return displayRotation;
        case 'exposure':
          return call.arguments['value'];
        case 'capture':
          return '/captured.jpg';
        default:
          return null;
      }
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidPhotoController.channel, null);
  });

  test('optical selection uses physical lenses at 3x and 5x', () {
    final lenses = [
      PhotoLens.fromMap(fixtureLens('wide', 1)),
      PhotoLens.fromMap(fixtureLens('tele3', 2.98)),
      PhotoLens.fromMap(fixtureLens('tele5', 5.03))
    ];
    expect(choosePhotoLens(lenses, 2).id, 'wide');
    expect(choosePhotoLens(lenses, 3).id, 'tele3');
    expect(choosePhotoLens(lenses, 5).id, 'tele5');
    expect(choosePhotoLens(lenses, 10).id, 'tele5');
  });

  test('automatic capture uses the maximum advertised size, including 10 MP',
      () {
    final lens = PhotoLens.fromMap({
      ...fixtureLens('tele3', 3),
      'sizes': [
        {'width': 1920, 'height': 1080},
        {'width': 3648, 'height': 2736},
      ],
    });
    expect(lens.captureModes.map((mode) => mode.width), [3648, 1920]);
  });

  test('texture sensor rotation is not applied a second time', () {
    expect(texturePreviewQuarterTurns(0), 0);
    expect(texturePreviewQuarterTurns(90), 3);
    expect(texturePreviewQuarterTurns(180), 2);
    expect(texturePreviewQuarterTurns(270), 1);
    expect(orientedPreviewSize(const Size(1440, 1080), 90, 0),
        const Size(1080, 1440));
    expect(orientedPreviewSize(const Size(1440, 1080), 270, 90),
        const Size(1440, 1080));
  });

  test('capture never invents a 200 MP mode absent from capabilities',
      () async {
    final catalog = await AndroidPhotoController.discover();
    final telephoto = catalog.singleWhere((l) => l.id == 'tele5');
    expect(telephoto.captureModes.single.pixels, 12000000);
  });

  test('200 MP uses advertised dimensions and maximum sensor pixel mode',
      () async {
    final lens =
        PhotoLens.fromMap(fixtureLens('wide', 1, highResolution: true));
    final high = lens.captureModes.first;
    expect(high.width, 16320);
    final controller = AndroidPhotoController(lens, high);
    await controller.initialize();
    expect(calls.singleWhere((c) => c.method == 'open').arguments,
        containsPair('maximumPixelMode', true));
    expect(calls.singleWhere((c) => c.method == 'open').arguments,
        containsPair('width', 16320));
    expect((await controller.takePicture()).path, '/captured.jpg');
    await controller.dispose();
    await controller.dispose();
    expect(calls.where((c) => c.method == 'close'), hasLength(1));
  });

  test('aliases preserve modes and their actual opening route', () async {
    catalog = [
      fixtureLens('main', 1),
      {
        ...fixtureLens('alias', 1, highResolution: true),
        'openId': 'extra',
        'physicalId': null,
        'sizes': [
          {'width': 16320, 'height': 12240, 'maximumPixelMode': true},
          {'width': 16320, 'height': 12240, 'maximumPixelMode': false},
        ]
      }
    ];
    final lens = (await AndroidPhotoController.discover()).single;
    expect(lens.resolutions.length, 3);
    expect(lens.captureModes.map((r) => r.width), [16320, 16320, 4000]);
    final controller = AndroidPhotoController(lens, lens.captureModes.first);
    await controller.initialize();
    final args = calls.lastWhere((c) => c.method == 'open').arguments;
    expect(args['openId'], 'extra');
    expect(args['physicalId'], isNull);
    await controller.dispose();
  });

  test('disposing retained preview cannot close the newly opened camera',
      () async {
    final lens = (await AndroidPhotoController.discover()).first;
    final old = AndroidPhotoController(lens, lens.captureModes.first);
    await old.initialize();
    await old.suspendForSwitch();
    final next = AndroidPhotoController(lens, lens.captureModes.first,
        preserveRetiredOnClose: true);
    await next.initialize();
    await old.dispose();
    expect(calls.where((c) => c.method == 'close'), isEmpty);
    expect(calls.last.method, 'releaseTexture');
    expect(calls.last.arguments['texture'], 1);
    await next.dispose();
  });

  Future<void> show(WidgetTester tester, {bool landscape = false}) async {
    displayRotation = landscape ? 90 : 0;
    tester.view.physicalSize =
        landscape ? const Size(900, 420) : const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(home: CaptureScreen(useNativeCamera: true))));
    await tester.pumpAndSettle();
    expect(find.byType(NativePhotoPreview), findsOneWidget);
    final fit = find.descendant(
        of: find.byType(NativePhotoPreview), matching: find.byType(FittedBox));
    final render = tester.renderObject<RenderFittedBox>(fit);
    final matrix = render.child!.getTransformTo(render);
    expect(matrix.storage[0].abs(), closeTo(matrix.storage[5].abs(), .0001),
        reason: 'The preview must scale uniformly, without stretching');
    final rotation = tester.widget<RotatedBox>(find.descendant(
        of: find.byType(NativePhotoPreview),
        matching: find.byType(RotatedBox)));
    expect(rotation.quarterTurns, landscape ? 3 : 0);
  }

  testWidgets('zoom presets open 3x then 5x lenses without delayed handoff',
      (tester) async {
    await show(tester);
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'open').arguments['physicalId'],
        'tele3');
    expect(calls.lastWhere((c) => c.method == 'zoom').arguments['value'], 1);
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'open').arguments['physicalId'],
        'tele5');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an automatic zoom range cannot override physical 3x and 5x',
      (tester) async {
    catalog[0].addAll({
      'physicalId': null,
      'logicalZoomMin': .6,
      'logicalZoomMax': 10.0,
    });
    await show(tester);
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    expect(
        calls
            .where((c) => c.method == 'open')
            .map((c) => c.arguments['physicalId']),
        [null, 'tele3', 'tele5']);
    expect(calls.where((c) => c.method == 'suspend'), hasLength(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('selfie flips immediately and returns to the last rear lens',
      (tester) async {
    catalog.add({...fixtureLens('selfie', 1), 'front': true});
    await show(tester);
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    final flip = find.bySemanticsLabel('Basculer avant/arrière');
    await tester.tap(flip);
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'open').arguments['physicalId'],
        'selfie');
    await tester.tap(flip);
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'open').arguments['physicalId'],
        'tele3');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'highest resolution is automatic; rejection retries the same lens',
      (tester) async {
    catalog[0] = fixtureLens('wide', 1, highResolution: true);
    rejectHighResolution = true;
    await show(tester);
    final opens = calls.where((c) => c.method == 'open');
    expect(opens.map((c) => c.arguments['width']), [16320, 8160]);
    expect(opens.map((c) => c.arguments['physicalId']), ['wide', 'wide']);
    expect(find.bySemanticsLabel('Résolution photo'), findsNothing);
    await tester.tap(find.text('3:4'));
    await tester.pumpAndSettle();
    expect(find.text('9:16'), findsOneWidget);
    await tester.tap(find.text('1:1'));
    await tester.pumpAndSettle();
    expect(find.text('1:1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('landscape adapts framing and controls without overflow',
      (tester) async {
    await show(tester, landscape: true);
    expect(
        tester
            .widget<NativePhotoPreview>(find.byType(NativePhotoPreview))
            .landscape,
        isTrue);
    expect(find.text('4:3'), findsOneWidget);
    final shutter = find.bySemanticsLabel('Prendre la photo');
    final shutterPosition = tester.getCenter(shutter);
    final zoomPosition = tester.getCenter(find.text('3'));
    await tester.tap(find.text('4:3'));
    await tester.pumpAndSettle();
    expect(find.text('16:9'), findsOneWidget);
    await tester.tap(find.text('16:9'));
    await tester.pumpAndSettle();
    final viewport = tester.getSize(find.byType(NativePhotoPreview));
    expect(viewport.aspectRatio, closeTo(16 / 9, .001));
    expect(tester.getCenter(shutter), shutterPosition);
    expect(tester.getCenter(find.text('3')), zoomPosition);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('portrait formats crop the full viewport while controls stay put',
      (tester) async {
    await show(tester);
    final shutter = find.bySemanticsLabel('Prendre la photo');
    final shutterPosition = tester.getCenter(shutter);
    final zoomPosition = tester.getCenter(find.text('3'));
    final preview = find.byType(NativePhotoPreview);
    expect(tester.getSize(preview).aspectRatio, closeTo(3 / 4, .001));
    for (final (current, next, ratio) in [
      ('3:4', '9:16', 9 / 16),
      ('9:16', '1:1', 1.0),
    ]) {
      await tester.tap(find.text(current));
      await tester.pumpAndSettle();
      await tester.tap(find.text(next));
      await tester.pumpAndSettle();
      expect(tester.getSize(preview).aspectRatio, closeTo(ratio, .001));
      if (next == '9:16') {
        final frame = tester.getRect(preview);
        expect(frame.left, 0);
        expect(frame.right, 420);
        expect(frame.top, closeTo(900 - frame.bottom, .001));
        expect(frame.contains(zoomPosition), isTrue);
      }
      expect(tester.getCenter(shutter), shutterPosition);
      expect(tester.getCenter(find.text('3')), zoomPosition);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shutter stays inactive while a lens is opening', (tester) async {
    await show(tester);
    openGate = Completer<void>();
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.tap(find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Prendre la photo'));
    await tester.pump();
    expect(calls.where((c) => c.method == 'capture'), isEmpty);
    openGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(NativePhotoPreview), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('zoom opens the highest resolution on each lens independently',
      (tester) async {
    catalog[1]['sizes'] = [
      {'width': 3648, 'height': 2736, 'maximumPixelMode': false}
    ];
    catalog.last['sizes'] = [
      {'width': 8160, 'height': 6120, 'maximumPixelMode': false}
    ];
    await show(tester);
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    final tele3 = calls.lastWhere((c) => c.method == 'open').arguments;
    expect(tele3['physicalId'], 'tele3');
    expect(tele3['width'], 3648);
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    final args = calls.lastWhere((c) => c.method == 'open').arguments;
    expect(args['physicalId'], 'tele5');
    expect(args['width'], 8160);
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'open').arguments['width'], 4000);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'old preview and zoom controls remain while opening; latest zoom wins',
      (tester) async {
    await show(tester);
    final old = tester
        .widget<NativePhotoPreview>(find.byType(NativePhotoPreview))
        .controller;
    openGate = Completer<void>();
    await tester.tap(find.text('3'));
    await tester.pump();
    expect(find.byType(NativePhotoPreview), findsOneWidget);
    expect(
        tester
            .widget<NativePhotoPreview>(find.byType(NativePhotoPreview))
            .controller,
        same(old));
    expect(calls.where((c) => c.method == 'releaseTexture'), isEmpty);
    await tester.pump(const Duration(milliseconds: 160));
    expect(
      find.ancestor(
        of: find.byType(NativePhotoPreview),
        matching: find.byWidgetPredicate((widget) =>
            widget is Transform && widget.transform.storage[0] > 1.1),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('5'));
    await tester.pump();
    openGate!.complete();
    await tester.pumpAndSettle();
    final args = calls.lastWhere((c) => c.method == 'open').arguments;
    expect(args['physicalId'], 'tele5');
    expect(args['zoom'], 1);
    expect(calls.lastWhere((c) => c.method == 'zoom').arguments['value'], 1);
    expect(calls.where((c) => c.method == 'releaseTexture'), hasLength(2));
    expect(find.byType(NativePhotoPreview), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dragging zoom streams first and changes optical lens on release',
      (tester) async {
    await show(tester);
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('1×')));
    await gesture.moveBy(const Offset(22, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(250, 0));
    await tester.pump();
    expect(calls.where((c) => c.method == 'zoom'), isNotEmpty);
    expect(calls.where((c) => c.method == 'open'), hasLength(1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'open'), hasLength(2));
    expect(calls.lastWhere((c) => c.method == 'open').arguments['physicalId'],
        'tele5');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed telephoto still applies digital zoom to previous lens',
      (tester) async {
    await show(tester);
    rejectTelephoto = true;
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'open').arguments['physicalId'],
        'wide');
    expect(calls.lastWhere((c) => c.method == 'zoom').arguments['value'], 5);
    expect(find.byType(NativePhotoPreview), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

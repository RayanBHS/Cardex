import 'dart:async';
import 'dart:io';
import 'package:cardex/core/services/thumbnail_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  final String root;
  _Paths(this.root);
  @override
  Future<String?> getTemporaryPath() async => root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late PathProviderPlatform originalPaths;
  final started = <String>[];
  final gates = <String, Completer<void>>{};

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cardex_scheduler');
    originalPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(directory.path);
    ThumbnailService.debugUseNativeDecoder = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ThumbnailService.channel, (call) async {
      expect(call.method, 'create');
      final source = call.arguments['source'] as String;
      started.add(source);
      await gates[source]?.future;
      final target = call.arguments['target'] as String;
      await File(target).writeAsString('test-native-thumbnail');
      return target;
    });
  });

  tearDown(() async {
    for (final gate in gates.values) {
      if (!gate.isCompleted) gate.complete();
    }
    await ThumbnailService.clear();
    ThumbnailService.debugUseNativeDecoder = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ThumbnailService.channel, null);
    PathProviderPlatform.instance = originalPaths;
    await directory.delete(recursive: true);
    gates.clear();
    started.clear();
  });

  Future<String> source(String name) async {
    final file = File('${directory.path}/$name.jpg');
    await file.writeAsString('original-$name');
    return file.path;
  }

  Future<void> until(bool Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Scheduler failed to progress');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  test(
      'cached images bypass two busy decoders; offscreen requests are cancelled',
      () async {
    final cached = await source('cached');
    final ready = await ThumbnailService.forImage(cached);
    final first = await source('first');
    final second = await source('second');
    gates[first] = Completer<void>();
    gates[second] = Completer<void>();
    final a = ThumbnailService.request(first);
    final b = ThumbnailService.request(second);
    await until(() => started.contains(first) && started.contains(second));
    final offscreen = await source('offscreen');
    final cancelled = ThumbnailService.request(offscreen);
    cancelled.cancel();
    expect((await cancelled.future).path, offscreen);
    final hit = await ThumbnailService.request(cached)
        .future
        .timeout(const Duration(seconds: 1));
    expect(hit.path, ready.path);
    expect(started.where((path) => path == cached), hasLength(1));
    gates[first]!.complete();
    gates[second]!.complete();
    await Future.wait([a.future, b.future]);
    expect(started, isNot(contains(offscreen)));
  });

  test(
      'visible requests overtake background preparation; duplicate cells share one decode',
      () async {
    final first = await source('first');
    final second = await source('second');
    gates[first] = Completer<void>();
    gates[second] = Completer<void>();
    final a = ThumbnailService.request(first);
    final duplicate = ThumbnailService.request(first);
    final b = ThumbnailService.request(second);
    await until(() => started.length == 2);
    final background = await source('background');
    final visible = await source('visible');
    final prepare = ThumbnailService.forImage(background);
    final cell = ThumbnailService.request(visible);
    // Wait for file lookups to finish while both decoders remain occupied.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    gates[first]!.complete();
    await Future.wait([a.future, duplicate.future, cell.future, prepare]);
    expect(started.where((path) => path == first), hasLength(1));
    expect(started.indexOf(visible), lessThan(started.indexOf(background)));
    gates[second]!.complete();
    await b.future;
  });
}

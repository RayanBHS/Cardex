import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'image_optimizer.dart';

/// A visible cell owns a request. Leaving the viewport cancels work that has
/// not started, instead of making the next screen wait for offscreen photos.
class ThumbnailRequest {
  final Future<File> future;
  final VoidCallback _cancel;
  bool _released = false;
  ThumbnailRequest._(this.future, this._cancel);
  void cancel() {
    if (_released) return;
    _released = true;
    _cancel();
  }
}

class _ThumbnailJob {
  final String path;
  final Completer<File> result = Completer<File>();
  int listeners = 1;
  bool visible;
  bool started = false;
  File? target;
  _ThumbnailJob(this.path, this.visible);
}

class ThumbnailService {
  static const channel = MethodChannel('cardex/thumbnails');
  @visibleForTesting
  static bool debugUseNativeDecoder = false;
  static final _jobs = <String, _ThumbnailJob>{};
  static final _memory = <String, File>{};
  static final _waiting = <_ThumbnailJob>[];
  static int _running = 0;
  static int _created = 0;
  static Future<void>? _maintenance;
  static DateTime _lastTrim = DateTime.fromMillisecondsSinceEpoch(0);

  /// Used at import/save time. Visible requests take priority over preparation.
  static Future<File> forImage(String path) =>
      request(path, visible: false).future;

  static ThumbnailRequest request(String path, {bool visible = true}) {
    final cached = _memory.remove(path);
    if (cached != null) {
      _memory[path] = cached;
      return ThumbnailRequest._(Future.value(cached), () {});
    }
    final existing = _jobs[path];
    if (existing != null) {
      existing.listeners++;
      existing.visible |= visible;
      return _handle(existing);
    }
    final job = _ThumbnailJob(path, visible);
    _jobs[path] = job;
    unawaited(_lookup(job));
    return _handle(job);
  }

  static ThumbnailRequest _handle(_ThumbnailJob job) =>
      ThumbnailRequest._(job.result.future, () {
        if (--job.listeners == 0 && !job.started) {
          _waiting.remove(job);
          _finish(job, File(job.path), remember: false);
        }
      });

  static Future<File> _target(String path) async {
    final stat = await File(path).stat();
    final key = const Uuid().v5(Namespace.url.value,
        '$path:${stat.modified.microsecondsSinceEpoch}:${stat.size}:native-v2');
    final dir = await getTemporaryDirectory();
    return File('${dir.path}/cardex_thumb_$key.jpg');
  }

  // Disk hits bypass the decoder queue entirely.
  static Future<void> _lookup(_ThumbnailJob job) async {
    try {
      final source = File(job.path);
      if (!await source.exists()) {
        _finish(job, source, remember: false);
        return;
      }
      final target = await _target(job.path);
      if (job.result.isCompleted) return;
      if (await target.exists()) {
        _finish(job, target);
        return;
      }
      job.target = target;
      _waiting.add(job);
      _drain();
    } catch (_) {
      _finish(job, File(job.path), remember: false);
    }
  }

  static void _drain() {
    while (_running < 2 && _waiting.isNotEmpty) {
      final visible = _waiting.lastIndexWhere((job) => job.visible);
      final job = _waiting.removeAt(visible < 0 ? 0 : visible);
      if (job.result.isCompleted) continue;
      job.started = true;
      _running++;
      unawaited(_decode(job));
    }
  }

  static Future<void> _decode(_ThumbnailJob job) async {
    final source = File(job.path);
    try {
      final target = job.target!;
      if (Platform.isAndroid || debugUseNativeDecoder) {
        await channel.invokeMethod<String>('create', {
          'source': source.path,
          'target': target.path,
        });
      } else {
        // Desktop/iOS fallback; Android uses sampled native decoding, including HEIF.
        final bytes = await compute(resizeAndEncodeJpeg,
            EncodeRequest(await source.readAsBytes(), 768, 82));
        if (bytes == null) throw const FormatException('Unsupported photo');
        await target.writeAsBytes(bytes);
      }
      if (!await target.exists()) {
        throw const FileSystemException('Missing thumbnail');
      }
      _created++;
      _finish(job, target);
    } catch (_) {
      _finish(job, source, remember: false);
    } finally {
      _running--;
      _drain();
      if (_running == 0 &&
          _waiting.isEmpty &&
          _created >= 64 &&
          DateTime.now().difference(_lastTrim) > const Duration(minutes: 1)) {
        _created = 0;
        _lastTrim = DateTime.now();
        _maintenance ??= _trim().whenComplete(() => _maintenance = null);
      }
    }
  }

  static void _finish(_ThumbnailJob job, File file, {bool remember = true}) {
    if (job.result.isCompleted) return;
    if (identical(_jobs[job.path], job)) _jobs.remove(job.path);
    if (remember) {
      _memory[job.path] = file;
      while (_memory.length > 256) {
        _memory.remove(_memory.keys.first);
      }
    }
    job.result.complete(file);
  }

  static Future<void> _trim() async {
    try {
      final dir = await getTemporaryDirectory();
      final files = <(File, FileStat)>[];
      var bytes = 0;
      await for (final file in dir.list()) {
        if (file is File &&
            file.uri.pathSegments.last.startsWith('cardex_thumb_')) {
          final stat = await file.stat();
          bytes += stat.size;
          files.add((file, stat));
        }
      }
      if (bytes <= 256 * 1024 * 1024) return;
      files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      for (final (file, stat) in files) {
        if (bytes <= 224 * 1024 * 1024) break;
        await file.delete();
        bytes -= stat.size;
        _memory.removeWhere((_, cached) => cached.path == file.path);
      }
    } catch (_) {/* Cache maintenance never interrupts browsing. */}
  }

  static Future<void> clear() async {
    await Future.wait(_jobs.values.map((job) => job.result.future).toList());
    await _maintenance;
    _memory.clear();
    final dir = await getTemporaryDirectory();
    await for (final file in dir.list()) {
      if (file is File &&
          file.uri.pathSegments.last.startsWith('cardex_thumb_')) {
        await file.delete();
      }
    }
  }

  static Future<void> deleteForImage(String path) async {
    await _jobs[path]?.result.future;
    _memory.remove(path);
    if (!await File(path).exists()) return;
    final target = await _target(path);
    if (await target.exists()) await target.delete();
  }
}

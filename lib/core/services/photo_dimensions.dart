import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';

/// Header-only dimensions: do not decode a 200 MP bitmap to lay out a preview.
Future<ui.Size> readPhotoDimensions(File file) async {
  if (Platform.isAndroid) {
    final size = (await const MethodChannel('cardex/thumbnails')
        .invokeMapMethod<String, int>('dimensions', {'source': file.path}))!;
    return ui.Size(size['width']!.toDouble(), size['height']!.toDouble());
  }
  final buffer = await ui.ImmutableBuffer.fromFilePath(file.path);
  ui.ImageDescriptor? descriptor;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    return ui.Size(descriptor.width.toDouble(), descriptor.height.toDouble());
  } finally {
    descriptor?.dispose();
    buffer.dispose();
  }
}

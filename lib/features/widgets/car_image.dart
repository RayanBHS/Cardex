import 'dart:io';
import '../../core/services/thumbnail_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class CarImage extends StatefulWidget {
  final String imagePath;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const CarImage({
    super.key,
    required this.imagePath,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
  });

  @override
  State<CarImage> createState() => _CarImageState();
}

class _CarImageState extends State<CarImage> {
  ThumbnailRequest? _thumbnail;
  String get imagePath => widget.imagePath;
  double? get width => widget.width;
  double? get height => widget.height;
  BoxFit get fit => widget.fit;
  BorderRadius? get borderRadius => widget.borderRadius;

  @override
  void didUpdateWidget(CarImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != imagePath) {
      _thumbnail?.cancel();
      _thumbnail = null;
    }
  }

  @override
  void dispose() {
    _thumbnail?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isNetwork =
        imagePath.startsWith('http://') || imagePath.startsWith('https://');

    return LayoutBuilder(builder: (context, constraints) {
      final logicalWidth =
          constraints.hasBoundedWidth ? constraints.maxWidth : (width ?? 600);
      final pixels =
          (((logicalWidth * MediaQuery.devicePixelRatioOf(context)) / 64)
                      .ceil() *
                  64)
              .clamp(64, 2048);
      Widget local(File file) => Image.file(file,
          width: width,
          height: height,
          cacheWidth: pixels,
          fit: fit,
          errorBuilder: (context, error, stack) => file.path != imagePath
              ? Image.file(File(imagePath),
                  width: width,
                  height: height,
                  cacheWidth: pixels,
                  fit: fit,
                  errorBuilder: (_, __, ___) => _buildErrorPlaceholder())
              : _buildErrorPlaceholder());
      final Widget image = isNetwork
          ? CachedNetworkImage(
              imageUrl: imagePath,
              width: width,
              height: height,
              memCacheWidth: pixels,
              fit: fit,
              placeholder: (_, __) => SizedBox(
                  width: width,
                  height: height,
                  child: const ColoredBox(color: Color(0xFF242428))),
              errorWidget: (_, __, ___) => _buildErrorPlaceholder())
          : pixels <= 768
              ? FutureBuilder<File>(
                  key: ValueKey(imagePath),
                  future: (_thumbnail ??= ThumbnailService.request(imagePath))
                      .future,
                  builder: (_, snapshot) => snapshot.hasData
                      ? local(snapshot.data!)
                      : SizedBox(
                          width: width,
                          height: height,
                          child: const ColoredBox(color: Color(0xFF242428))))
              : local(File(imagePath));
      return borderRadius == null
          ? image
          : ClipRRect(borderRadius: borderRadius!, child: image);
    });
  }

  Widget _buildErrorPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: Colors.grey[900],
      child: const Center(
        child: Icon(
          Icons.directions_car_rounded,
          color: Colors.white54,
          size: 32,
        ),
      ),
    );
  }
}

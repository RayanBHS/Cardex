import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/services/photo_dimensions.dart';
import '../../core/theme/liquid_glass.dart';

/// Parametres du recadrage, transmis a l'isolate.
class CropRequest {
  final Uint8List bytes;

  /// Quarts de tour dans le sens horaire (0 a 3).
  final int quarterTurns;
  final bool flipped;

  /// Zone retenue, en fractions de l'image tournee puis retournee.
  final Rect rect;
  final int quality;

  const CropRequest(this.bytes, this.quarterTurns, this.flipped, this.rect,
      {this.quality = 92});
}

/// Applique orientation EXIF, rotation, miroir puis recadrage, dans cet
/// ordre — exactement celui de l'apercu du studio, pour que la photo obtenue
/// soit celle qu'on a cadree. Point d'entree d'isolate.
Uint8List? bakeCrop(CropRequest r) {
  final decoded = img.decodeImage(r.bytes);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  final turns = r.quarterTurns % 4;
  if (turns != 0) image = img.copyRotate(image, angle: 90 * turns);
  if (r.flipped) image = img.flipHorizontal(image);

  final x = (r.rect.left * image.width).round().clamp(0, image.width - 1);
  final y = (r.rect.top * image.height).round().clamp(0, image.height - 1);
  final w = (r.rect.width * image.width).round().clamp(1, image.width - x);
  final h = (r.rect.height * image.height).round().clamp(1, image.height - y);
  final cropped = img.copyCrop(image, x: x, y: y, width: w, height: h);
  return img.encodeJpg(cropped, quality: r.quality);
}

/// Formats proposes. `null` = libre, `0` = format d'origine de la photo.
class _Format {
  final String label;
  final double? ratio;
  const _Format(this.label, this.ratio);
}

const _formats = [
  _Format('Libre', null),
  _Format('Original', 0),
  _Format('1:1', 1),
  _Format('4:3', 4 / 3),
  _Format('3:4', 3 / 4),
  _Format('16:9', 16 / 9),
  _Format('9:16', 9 / 16),
];

enum _Grip { none, move, tl, tr, bl, br, left, right, top, bottom }

/// Studio de recadrage : rotation par quarts de tour, miroir, formats, cadre
/// deplacable et redimensionnable par ses coins et ses bords.
///
/// Renvoie le fichier recadre, ou `null` si l'on annule.
class CropStudio extends StatefulWidget {
  /// Image a recadrer (eventuellement deja recadree).
  final File source;

  /// Photo d'origine, pour « Rétablir ».
  final File original;

  const CropStudio({super.key, required this.source, required this.original});

  @override
  State<CropStudio> createState() => _CropStudioState();
}

class _CropStudioState extends State<CropStudio> {
  late File _file = widget.source;
  Size? _imageSize; // pixels, orientation EXIF appliquee
  int _turns = 0;
  bool _flipped = false;
  Rect _rect = const Rect.fromLTWH(0, 0, 1, 1);
  int _format = 0;
  bool _busy = false;

  _Grip _grip = _Grip.none;
  Size _box = Size.zero;

  static const double _minSide = 0.08;

  @override
  void initState() {
    super.initState();
    _load(_file);
  }

  Future<void> _load(File file) async {
    try {
      final decoded = await readPhotoDimensions(file);
      if (!mounted) return;
      setState(() {
        _file = file;
        _imageSize = Size(decoded.width.toDouble(), decoded.height.toDouble());
      });
    } catch (_) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  /// Taille en pixels de l'image telle qu'affichee (apres rotation).
  Size get _shown {
    final s = _imageSize ?? const Size(4, 3);
    return _turns.isOdd ? Size(s.height, s.width) : s;
  }

  double? get _lockedRatio {
    final f = _formats[_format].ratio;
    if (f == null) return null;
    if (f == 0) return _shown.width / _shown.height;
    return f;
  }

  bool get _changed =>
      _turns != 0 ||
      _flipped ||
      _rect != const Rect.fromLTWH(0, 0, 1, 1) ||
      _file.path != widget.original.path;

  /// Plus grand cadre centre au format [ratio] (largeur / hauteur en pixels).
  Rect _fitRatio(double ratio) {
    final shown = _shown;
    var w = 1.0;
    var h = (shown.width * w) / (ratio * shown.height);
    if (h > 1) {
      h = 1;
      w = ratio * shown.height * h / shown.width;
    }
    return Rect.fromLTWH((1 - w) / 2, (1 - h) / 2, w, h);
  }

  void _selectFormat(int i) {
    HapticFeedback.selectionClick();
    setState(() {
      _format = i;
      final r = _lockedRatio;
      _rect = r == null ? _rect : _fitRatio(r);
    });
  }

  void _rotateLeft() {
    HapticFeedback.selectionClick();
    setState(() {
      _turns = (_turns + 3) % 4;
      final r = _rect;
      // Un quart de tour a gauche : (x, y) -> (y, 1 - x).
      _rect = Rect.fromLTWH(r.top, 1 - r.left - r.width, r.height, r.width);
      final lock = _lockedRatio;
      if (lock != null && _formats[_format].ratio != 0) _rect = _fitRatio(lock);
    });
  }

  void _flip() {
    HapticFeedback.selectionClick();
    setState(() {
      _flipped = !_flipped;
      _rect = Rect.fromLTWH(
          1 - _rect.left - _rect.width, _rect.top, _rect.width, _rect.height);
    });
  }

  Future<void> _reset() async {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _turns = 0;
      _flipped = false;
      _format = 0;
      _rect = const Rect.fromLTWH(0, 0, 1, 1);
    });
    if (_file.path != widget.original.path) await _load(widget.original);
  }

  Future<void> _done() async {
    if (!_changed) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _busy = true);
    try {
      File? file;
      if (Platform.isAndroid) {
        final native = await const MethodChannel('cardex/thumbnails')
            .invokeMethod<String>('edit', {
          'source': _file.path,
          'turns': _turns,
          'flipped': _flipped,
          'left': _rect.left,
          'top': _rect.top,
          'width': _rect.width,
          'height': _rect.height,
        });
        if (native != null) file = File(native);
      }
      if (file == null) {
        final bytes = await _file.readAsBytes();
        final out = await compute(
            bakeCrop, CropRequest(bytes, _turns, _flipped, _rect));
        if (out == null) throw StateError('image illisible');
        final dir = await getTemporaryDirectory();
        file = File(path.join(
            dir.path, 'baked_${DateTime.now().millisecondsSinceEpoch}.jpg'));
        await file.writeAsBytes(out);
      }
      if (mounted) Navigator.of(context).pop(file);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Le recadrage a échoué, la photo est inchangée.')),
      );
    }
  }

  // ── Gestes sur le cadre ───────────────────────────────────────────────────

  _Grip _hit(Offset p) {
    final r = Rect.fromLTRB(
      _rect.left * _box.width,
      _rect.top * _box.height,
      _rect.right * _box.width,
      _rect.bottom * _box.height,
    );
    const corner = 32.0, edge = 24.0;
    bool near(Offset a) => (p - a).distance < corner;
    if (near(r.topLeft)) return _Grip.tl;
    if (near(r.topRight)) return _Grip.tr;
    if (near(r.bottomLeft)) return _Grip.bl;
    if (near(r.bottomRight)) return _Grip.br;
    if (_lockedRatio == null) {
      final inY = p.dy > r.top && p.dy < r.bottom;
      final inX = p.dx > r.left && p.dx < r.right;
      if (inY && (p.dx - r.left).abs() < edge) return _Grip.left;
      if (inY && (p.dx - r.right).abs() < edge) return _Grip.right;
      if (inX && (p.dy - r.top).abs() < edge) return _Grip.top;
      if (inX && (p.dy - r.bottom).abs() < edge) return _Grip.bottom;
    }
    if (r.contains(p)) return _Grip.move;
    return _Grip.none;
  }

  void _drag(Offset delta) {
    final dx = delta.dx / _box.width;
    final dy = delta.dy / _box.height;
    var l = _rect.left, t = _rect.top, r = _rect.right, b = _rect.bottom;

    switch (_grip) {
      case _Grip.none:
        return;
      case _Grip.move:
        final nl = (l + dx).clamp(0.0, 1 - _rect.width);
        final nt = (t + dy).clamp(0.0, 1 - _rect.height);
        setState(
            () => _rect = Rect.fromLTWH(nl, nt, _rect.width, _rect.height));
        return;
      case _Grip.left:
        l = (l + dx).clamp(0.0, r - _minSide);
      case _Grip.right:
        r = (r + dx).clamp(l + _minSide, 1.0);
      case _Grip.top:
        t = (t + dy).clamp(0.0, b - _minSide);
      case _Grip.bottom:
        b = (b + dy).clamp(t + _minSide, 1.0);
      case _Grip.tl:
      case _Grip.tr:
      case _Grip.bl:
      case _Grip.br:
        final left = _grip == _Grip.tl || _grip == _Grip.bl;
        final top = _grip == _Grip.tl || _grip == _Grip.tr;
        if (left) {
          l = (l + dx).clamp(0.0, r - _minSide);
        } else {
          r = (r + dx).clamp(l + _minSide, 1.0);
        }
        if (top) {
          t = (t + dy).clamp(0.0, b - _minSide);
        } else {
          b = (b + dy).clamp(t + _minSide, 1.0);
        }
        final lock = _lockedRatio;
        if (lock != null) {
          // Le coin oppose reste fixe ; la hauteur suit la largeur au format
          // impose, en restant dans l'image.
          final shown = _shown;
          final ax = left ? r : l, ay = top ? b : t;
          var w = (r - l);
          var h = w * shown.width / (lock * shown.height);
          final maxH = top ? ay : 1 - ay;
          if (h > maxH) {
            h = maxH;
            w = h * lock * shown.height / shown.width;
          }
          final minW =
              math.max(_minSide, _minSide * lock * shown.height / shown.width);
          if (w < minW) {
            w = minW;
            h = w * shown.width / (lock * shown.height);
          }
          l = left ? ax - w : ax;
          r = left ? ax : ax + w;
          t = top ? ay - h : ay;
          b = top ? ay : ay + h;
        }
    }
    setState(() => _rect = Rect.fromLTRB(l, t, r, b));
  }

  // ── Interface ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(child: _buildCanvas()),
              const SizedBox(height: 12),
              _buildFormats(),
              const SizedBox(height: 14),
              _buildTools(),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Annuler'),
          ),
          Expanded(
            child: Text(
              'Recadrer',
              textAlign: TextAlign.center,
              style: AppFonts.redHat(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          SizedBox(
            width: 92,
            height: 40,
            child: ElevatedButton(
              onPressed: _busy || _imageSize == null ? null : _done,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                minimumSize: const Size(0, 40),
                padding: EdgeInsets.zero,
              ),
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black),
                    )
                  : const Text('OK'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCanvas() {
    if (_imageSize == null) {
      return const Center(
          child:
              CircularProgressIndicator(color: Colors.white, strokeWidth: 2));
    }
    return LayoutBuilder(
      builder: (context, c) {
        const pad = 24.0;
        final shown = _shown;
        final maxW = c.maxWidth - pad * 2, maxH = c.maxHeight - pad * 2;
        final scale = math.min(maxW / shown.width, maxH / shown.height);
        _box = Size(shown.width * scale, shown.height * scale);

        Widget image = RotatedBox(
          quarterTurns: _turns,
          child: Image.file(_file,
              cacheWidth: 2048, fit: BoxFit.fill, gaplessPlayback: true),
        );
        if (_flipped) {
          image = Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(-1, 1, 1),
            child: image,
          );
        }

        return Center(
          child: SizedBox(
            width: _box.width,
            height: _box.height,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) => _grip = _hit(d.localPosition),
              onPanUpdate: (d) => _drag(d.delta),
              onPanEnd: (_) => setState(() => _grip = _Grip.none),
              onPanCancel: () => setState(() => _grip = _Grip.none),
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  image,
                  CustomPaint(
                    painter: _CropPainter(
                      rect: Rect.fromLTRB(
                        _rect.left * _box.width,
                        _rect.top * _box.height,
                        _rect.right * _box.width,
                        _rect.bottom * _box.height,
                      ),
                      active: _grip != _Grip.none,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFormats() {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: _formats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final selected = i == _format;
          return GlassPress(
            onTap: () => _selectFormat(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _formats[i].label,
                style: AppFonts.redHat(
                  color: selected ? Colors.black : Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTools() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        LiquidGlassCircle(
          icon: Icons.rotate_90_degrees_ccw_rounded,
          size: 48,
          iconSize: 22,
          tone: GlassTone.dock,
          iconColor: Colors.white,
          tooltip: 'Pivoter',
          onTap: _busy ? null : _rotateLeft,
        ),
        const SizedBox(width: 14),
        LiquidGlassCircle(
          icon: Icons.flip_rounded,
          size: 48,
          iconSize: 22,
          tone: GlassTone.dock,
          iconColor: Colors.white,
          tooltip: 'Miroir',
          onTap: _busy ? null : _flip,
        ),
        const SizedBox(width: 14),
        GlassPress(
          onTap: _busy || !_changed ? null : _reset,
          child: GlassSurface(
            tone: GlassTone.dock,
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Center(
              widthFactor: 1,
              child: Text(
                'Rétablir',
                style: AppFonts.redHat(
                  color: Colors.white.withValues(alpha: _changed ? 1 : 0.4),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Voile hors du cadre, cadre, grille des tiers et coins.
class _CropPainter extends CustomPainter {
  final Rect rect;
  final bool active;

  _CropPainter({required this.rect, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(rect);
    canvas.drawPath(outside,
        Paint()..color = Colors.black.withValues(alpha: active ? 0.45 : 0.62));

    final line = Paint()
      ..color = Colors.white.withValues(alpha: active ? 0.55 : 0.35)
      ..strokeWidth = 0.7;
    for (var i = 1; i < 3; i++) {
      final x = rect.left + rect.width * i / 3;
      final y = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), line);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), line);
    }

    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final corner = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    const len = 20.0;
    void l(Offset a, Offset b) => canvas.drawLine(a, b, corner);
    final r = rect.deflate(1.5);
    l(r.topLeft, r.topLeft + const Offset(len, 0));
    l(r.topLeft, r.topLeft + const Offset(0, len));
    l(r.topRight, r.topRight + const Offset(-len, 0));
    l(r.topRight, r.topRight + const Offset(0, len));
    l(r.bottomLeft, r.bottomLeft + const Offset(len, 0));
    l(r.bottomLeft, r.bottomLeft + const Offset(0, -len));
    l(r.bottomRight, r.bottomRight + const Offset(-len, 0));
    l(r.bottomRight, r.bottomRight + const Offset(0, -len));
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.rect != rect || old.active != active;
}

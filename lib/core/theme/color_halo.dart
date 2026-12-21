import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Halo d'ambiance : trois nappes floues de teintes voisines d'une couleur
/// identitaire, qui derivent lentement et se fondent dans le noir.
///
/// C'est la seule source de couleur d'ambiance admise par le systeme : elle
/// vient de l'objet affiche (ici, la couleur de la marque), jamais du decor.
class ColorHalo extends StatefulWidget {
  final Color color;

  /// Hauteur occupee avant le fondu complet vers le fond.
  final double height;

  const ColorHalo({super.key, required this.color, this.height = 560});

  @override
  State<ColorHalo> createState() => _ColorHaloState();
}

class _ColorHaloState extends State<ColorHalo> with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  /// Teintes voisines, ramenees a une saturation et une clarte qui chantent
  /// sur le noir quelle que soit la couleur d'origine.
  List<Color> get _tones {
    final hsl = HSLColor.fromColor(widget.color);
    final neutral = hsl.saturation < 0.12;
    HSLColor tone(double shift, double light) => HSLColor.fromAHSL(
          1,
          (hsl.hue + shift) % 360,
          neutral ? 0.08 : hsl.saturation.clamp(0.55, 0.9),
          light,
        );
    return [
      tone(0, 0.5).toColor(),
      tone(18, 0.56).toColor(),
      tone(-14, 0.44).toColor(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final tones = _tones;

    return IgnorePointer(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _drift,
              builder: (context, _) => CustomPaint(
                painter: _HaloPainter(tones, reduce ? 0 : _drift.value * 2 * math.pi),
              ),
            ),
            // Fondu vers le fond : la jonction avec la page ne se voit pas.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0.35), bg],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HaloPainter extends CustomPainter {
  final List<Color> tones;
  final double t;

  _HaloPainter(this.tones, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Chaque nappe suit sa propre orbite lente ; la respiration de l'opacite
    // donne vie sans jamais clignoter.
    final blobs = [
      (Offset(w * (0.30 + 0.12 * math.sin(t)), h * (0.22 + 0.06 * math.cos(t * 1.3))), w * 0.85, 0.50 + 0.05 * math.sin(t * 0.7)),
      (Offset(w * (0.78 + 0.10 * math.cos(t * 0.9)), h * (0.30 + 0.08 * math.sin(t * 1.1))), w * 0.75, 0.45 + 0.05 * math.cos(t)),
      (Offset(w * (0.52 + 0.14 * math.sin(t * 0.6 + 1)), h * (0.48 + 0.05 * math.cos(t * 0.8))), w * 0.70, 0.40 + 0.05 * math.sin(t * 1.2)),
    ];
    for (var i = 0; i < blobs.length; i++) {
      final (center, radius, alpha) = blobs[i];
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [tones[i].withValues(alpha: alpha), tones[i].withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.t != t || old.tones != tones;
}

import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_theme.dart';

/// Les trois intensites de verre du systeme « verre noir ».
///
/// Le verre n'a pas de couleur a lui : un voile presque transparent, un flou
/// qui sature et eclaircit ce qui passe derriere, et un reflet porte par le
/// seul bord. C'est le contenu en dessous qui le colore.
enum GlassTone {
  /// Pastilles, champs, boutons, titres flottants.
  verre,

  /// Commandes posees sur une image, selecteurs.
  leger,

  /// Grand panneau qui doit rester lisible sur tout fond (dock, menus).
  dock,
}

/// Matrice saturation x luminosite, equivalent de
/// `saturate(s) brightness(b)` en CSS.
ColorFilter _saturateBrightness(double s, double b) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;
  return ColorFilter.matrix(<double>[
    (sr + s) * b,
    sg * b,
    sb * b,
    0,
    0,
    sr * b,
    (sg + s) * b,
    sb * b,
    0,
    0,
    sr * b,
    sg * b,
    (sb + s) * b,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);
}

class _GlassSpec {
  final Color fill;
  final double blur;
  final double saturate;
  final double brightness;
  final double rimTop;
  final double rimBottom;
  final List<BoxShadow> shadow;

  const _GlassSpec({
    required this.fill,
    required this.blur,
    required this.saturate,
    required this.brightness,
    required this.rimTop,
    required this.rimBottom,
    required this.shadow,
  });

  static _GlassSpec of(GlassTone tone, bool isDark) {
    // Le systeme est pense pour le noir. En theme clair on garde la meme
    // matiere, avec un voile blanc pour que le texte sombre reste lisible.
    if (!isDark) {
      return _GlassSpec(
        fill: Colors.white
            .withValues(alpha: tone == GlassTone.leger ? 0.35 : 0.55),
        blur: tone == GlassTone.dock ? 28 : 14,
        saturate: 1.8,
        brightness: 1.05,
        rimTop: 0.7,
        rimBottom: 0.2,
        shadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      );
    }
    switch (tone) {
      case GlassTone.verre:
        return const _GlassSpec(
          fill: Color.fromRGBO(30, 30, 36, 0.30),
          blur: 14,
          saturate: 1.9,
          brightness: 1.12,
          rimTop: 0.32,
          rimBottom: 0.08,
          shadow: [
            BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.44),
                blurRadius: 40,
                offset: Offset(0, 16)),
          ],
        );
      case GlassTone.leger:
        return const _GlassSpec(
          fill: Color.fromRGBO(255, 255, 255, 0.07),
          blur: 14,
          saturate: 1.9,
          brightness: 1.12,
          rimTop: 0.40,
          rimBottom: 0.10,
          shadow: [
            BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.20),
                blurRadius: 18,
                offset: Offset(0, 6)),
          ],
        );
      case GlassTone.dock:
        return const _GlassSpec(
          fill: Color.fromRGBO(0, 0, 0, 0.14),
          blur: 28,
          saturate: 1.8,
          brightness: 0.62,
          rimTop: 0.22,
          rimBottom: 0.06,
          shadow: [
            BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.35),
                blurRadius: 60,
                offset: Offset(0, 24)),
          ],
        );
    }
  }
}

/// Reflet du bord : un trait d'un pixel, clair en haut, presque eteint en bas.
/// Equivalent des deux `inset` du CSS (Flutter n'a pas d'ombre interieure).
class _RimPainter extends CustomPainter {
  final BorderRadius radius;
  final double top;
  final double bottom;

  _RimPainter(this.radius, this.top, this.bottom);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: top),
          Colors.white.withValues(alpha: top * 0.25),
          Colors.white.withValues(alpha: bottom),
        ],
        stops: const [0, 0.35, 1],
      ).createShader(rect);
    canvas.drawRRect(radius.toRRect(rect).deflate(0.5), paint);
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.radius != radius || old.top != top || old.bottom != bottom;
}

/// Matiere de verre generique : forme quelconque, ton au choix.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final GlassTone tone;
  final BorderRadius borderRadius;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;

  /// Remplace le voile. A reserver aux cas ou la lisibilite l'exige.
  final Color? fill;
  final List<BoxShadow>? shadow;
  final bool rim;
  final bool blurBackdrop;

  const GlassSurface({
    super.key,
    required this.child,
    this.tone = GlassTone.verre,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.pill)),
    this.width,
    this.height,
    this.padding,
    this.fill,
    this.shadow,
    this.rim = true,
    this.blurBackdrop = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spec = _GlassSpec.of(tone, isDark);

    Widget content = Container(
      width: width,
      height: height,
      padding: padding,
      color: fill ?? (blurBackdrop ? spec.fill : const Color(0x66000000)),
      child: child,
    );
    if (blurBackdrop) {
      content = BackdropFilter.grouped(
        filter: ImageFilter.compose(
          outer: _saturateBrightness(spec.saturate, spec.brightness),
          inner: ImageFilter.blur(
              sigmaX: spec.blur, sigmaY: spec.blur, tileMode: TileMode.mirror),
        ),
        child: content,
      );
    }

    Widget surface = ClipRRect(
      borderRadius: borderRadius,
      child: content,
    );

    if (rim) {
      surface = CustomPaint(
        foregroundPainter:
            _RimPainter(borderRadius, spec.rimTop, spec.rimBottom),
        child: surface,
      );
    }

    // L'ombre est portee hors du decoupage, sinon elle serait rognee.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadow ?? (blurBackdrop ? spec.shadow : const []),
      ),
      child: surface,
    );
  }
}

/// Retour a l'appui : le verre s'enfonce legerement (jamais au survol).
class GlassPress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  const GlassPress(
      {super.key, required this.child, this.onTap, this.scale = 0.95});

  @override
  State<GlassPress> createState() => _GlassPressState();
}

class _GlassPressState extends State<GlassPress> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 160),
        curve: const Cubic(0.16, 1, 0.3, 1),
        child: widget.child,
      ),
    );
  }
}

/// Conteneur de verre (cartes, panneaux, groupes flottants).
class LiquidGlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final GlassTone tone;

  /// Voile de remplacement, pour une surface qui doit rester lisible.
  final Color? customColor;
  final List<BoxShadow>? customShadow;
  final VoidCallback? onTap;

  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.borderRadius = AppRadius.md,
    this.tone = GlassTone.verre,
    this.customColor,
    this.customShadow,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget glass = GlassPress(
      onTap: onTap,
      scale: 0.97,
      child: GlassSurface(
        tone: tone,
        borderRadius: BorderRadius.circular(borderRadius),
        width: width,
        height: height,
        padding: padding,
        fill: customColor,
        shadow: customShadow,
        child: child,
      ),
    );
    if (margin != null) glass = Padding(padding: margin!, child: glass);
    return glass;
  }
}

/// Capsule de verre : tout ce qui se touche.
class LiquidGlassPill extends StatelessWidget {
  final Widget child;
  final double? width;
  final double height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final GlassTone tone;
  final Color? customColor;

  const LiquidGlassPill({
    super.key,
    required this.child,
    this.width,
    this.height = 44.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.margin,
    this.onTap,
    this.tone = GlassTone.verre,
    this.customColor,
  });

  @override
  Widget build(BuildContext context) {
    Widget pill = GlassPress(
      onTap: onTap,
      child: GlassSurface(
        tone: tone,
        width: width,
        height: height,
        padding: padding,
        fill: customColor,
        child: child,
      ),
    );
    if (margin != null) pill = Padding(padding: margin!, child: pill);
    return pill;
  }
}

/// Bouton rond de verre (44 px par defaut) portant une icone.
class LiquidGlassCircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final GlassTone tone;
  final Color? iconColor;
  final String? tooltip;
  final bool blurBackdrop;

  const LiquidGlassCircle({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 44,
    this.iconSize = 22,
    this.tone = GlassTone.verre,
    this.iconColor,
    this.tooltip,
    this.blurBackdrop = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget button = GlassPress(
      onTap: onTap,
      scale: 0.93,
      child: GlassSurface(
        tone: tone,
        blurBackdrop: blurBackdrop,
        width: size,
        height: size,
        child: Center(
          child: Icon(icon,
              size: iconSize,
              color: iconColor ?? (isDark ? Colors.white : Colors.black87)),
        ),
      ),
    );
    if (tooltip != null) {
      button = Semantics(button: true, label: tooltip, child: button);
    }
    return button;
  }
}

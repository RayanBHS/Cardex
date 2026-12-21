import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_fonts.dart';

/// Marque Cardex : la silhouette de shooting brake dessinee par Rayan, d'un
/// seul trait d'epaisseur constante aux angles arrondis.
///
/// Meme geometrie que l'icone (tool/make_icons.py) : toute modification se
/// fait des deux cotes.
class CardexMark extends StatelessWidget {
  /// Largeur de la marque ; la hauteur suit les proportions du dessin.
  final double width;
  final Color color;

  const CardexMark({super.key, this.width = 170, this.color = Colors.white});

  static const double _x0 = 40, _y0 = 420, _w = 1030, _h = 290;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width * _h / _w,
      child: CustomPaint(painter: _MarkPainter(color)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  final Color color;
  _MarkPainter(this.color);

  /// Sommets du dessin d'origine, de l'avant bas vers l'arriere bas.
  static const _vertices = <Offset>[
    Offset(166, 688), Offset(70, 684), Offset(64, 680), // bas de caisse avant
    Offset(80, 650), Offset(72, 598), Offset(78, 590), // bouclier avant
    Offset(150, 548), // nez
    Offset(366, 515), // capot
    Offset(530, 451), Offset(565, 444), Offset(597, 441), Offset(612, 440), // pare-brise
    Offset(766, 446), Offset(961, 469), // pavillon jusqu'au becquet
    Offset(912, 490), Offset(918, 497), // sous le becquet
    Offset(960, 508), Offset(978, 515), Offset(1022, 545), // lunette
    Offset(1012, 578), Offset(1016, 586), Offset(1041, 603), // hayon
    Offset(1039, 650), Offset(1030, 658), Offset(968, 684), // bouclier arriere
    Offset(920, 684), // bas de caisse arriere
  ];
  static const _stroke = 18.0;
  static const _fillet = 26.0;

  static final Path _path = _buildPath();

  /// Polyligne aux angles arrondis : chaque sommet interieur devient une
  /// courbe quadratique tangente aux deux segments voisins.
  static Path _buildPath() {
    const v = _vertices;
    final path = Path()..moveTo(v.first.dx, v.first.dy);
    for (var i = 1; i < v.length - 1; i++) {
      final p = v[i - 1], c = v[i], n = v[i + 1];
      final d1 = (c - p).distance, d2 = (n - c).distance;
      final r = math.min(_fillet, math.min(d1 / 2, d2 / 2));
      final a = c + (p - c) * (r / d1);
      final b = c + (n - c) * (r / d2);
      path
        ..lineTo(a.dx, a.dy)
        ..quadraticBezierTo(c.dx, c.dy, b.dx, b.dy);
    }
    return path..lineTo(v.last.dx, v.last.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / CardexMark._w);
    canvas.translate(-CardexMark._x0, -CardexMark._y0);
    canvas.drawPath(
      _path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}

/// Ecran de demarrage : la marque seule sur noir, qui respire.
class CardexSplash extends StatefulWidget {
  const CardexSplash({super.key});

  @override
  State<CardexSplash> createState() => _CardexSplashState();
}

class _CardexSplashState extends State<CardexSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    // Material : le splash est pose au-dessus de l'app, hors de tout
    // Scaffold ; sans lui, le texte prend le style d'erreur (souligne jaune).
    return Material(
      color: Colors.black,
      child: Center(
        child: AnimatedBuilder(
          animation: _breath,
          builder: (context, child) {
            final t = reduce ? 1.0 : Curves.easeInOut.transform(_breath.value);
            return Opacity(
              opacity: 0.78 + 0.22 * t,
              child: Transform.scale(scale: 1 + 0.04 * t, child: child),
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CardexMark(width: 190),
              const SizedBox(height: 22),
              Text(
                'Cardex',
                style: AppFonts.redHat(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

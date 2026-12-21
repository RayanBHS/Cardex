import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../core/theme/app_fonts.dart';
import '../brands/brand_logo.dart';
import '../../core/database/brands_database.dart';
import '../../core/database/car_capture.dart';
import '../../core/models/car_specs.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/services/car_rarity_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  CONSTANTES DE LAYOUT — TOUTES FIXES, MATHÉMATIQUEMENT ALIGNÉES
// ─────────────────────────────────────────────────────────────────────────────
const double _kGap = 16.0; // Marge extérieure & espacement entre éléments
const double _kInfoW =
    280.0; // Largeur du panneau d'information à droite (FIXE)
const double _kPanelH =
    380.0; // Hauteur de la zone principale photo+stats (FIXE)
const double _kNameH = 64.0; // Hauteur du bloc du nom en bas (FIXE)
const double _kTopH =
    72.0; // Hauteur de la rangée supérieure (OVR + logos) (FIXE)

// Formule mathématique exacte des arrondis : Outer = Inner + Padding (ou Inner = Outer - Padding)
const double _kRadius = 32.0; // Arrondi extérieur carte
const double _kPhotoR =
    _kRadius - _kGap; // Arrondi intérieur photo = 32 - 16 = 16px

// Calcul des cases de statistiques :
//   InfoW = statW + gap + statW  =>  statW = (infoW - gap) / 2 = (280 - 16) / 2 = 132px
const double _kStatW = (_kInfoW - _kGap) / 2; // = 132px

//   PanelH = topH + gap + 3×statH + 2×gap  =>  3×statH = 380 - 72 - 3×16 = 260
//   statH = 260 / 3 = 86.66px
const double _kStatH = (_kPanelH - _kTopH - _kGap * 3) / 3;

// ─────────────────────────────────────────────────────────────────────────────

/// Logo CARDEX (icône de l'application) sans fond
class CardexAppLogo extends StatelessWidget {
  final double size;
  const CardexAppLogo({super.key, this.size = 38});

  @override
  Widget build(BuildContext context) {
    final candidates = [
      'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png',
      'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png',
      'android/app/src/main/res/mipmap-hdpi/ic_launcher.png',
    ];
    for (final p in candidates) {
      final f = File(p);
      if (f.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.file(f, width: size, height: size, fit: BoxFit.cover),
        );
      }
    }
    return Icon(Icons.directions_car_filled_rounded,
        size: size * 0.8, color: Colors.white70);
  }
}

/// Capture un RepaintBoundary en PNG haute résolution
Future<Uint8List?> captureCardAsPng(GlobalKey key,
    {double pixelRatio = 3.0}) async {
  try {
    final boundary =
        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class FifaCollectorCard extends StatefulWidget {
  final CarCapture capture;
  final CarEngineVariant? variant;
  final bool showStats;
  final bool showName;

  /// Appelé quand la photo est chargée et le widget prêt à être capturé en PNG
  final VoidCallback? onReady;

  const FifaCollectorCard({
    super.key,
    required this.capture,
    this.variant,
    this.onReady,
    this.showStats = true,
    this.showName = true,
  });

  @override
  State<FifaCollectorCard> createState() => _FifaCollectorCardState();
}

class _FifaCollectorCardState extends State<FifaCollectorCard> {
  double? _rawW, _rawH;

  /// Largeur de la photo = _kPanelH × (largeur/hauteur naturelle)
  double get _photoW {
    if (_rawW != null && _rawH != null && _rawH! > 0) {
      return _kPanelH * _rawW! / _rawH!;
    }
    return _kPanelH * 4 / 3; // Fallback ratio 4:3
  }

  double get _cardW =>
      _kGap + _photoW + (widget.showStats ? _kGap + _kInfoW : 0) + _kGap;
  double get _cardH => _kGap + _kPanelH + _kGap + _kNameH + _kGap;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(FifaCollectorCard old) {
    super.didUpdateWidget(old);
    if (old.capture.imagePath != widget.capture.imagePath) _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final path = widget.capture.imagePath;
      if (path.startsWith('http')) {
        if (mounted) {
          Future<void>.delayed(const Duration(milliseconds: 250), () {
            if (mounted) widget.onReady?.call();
          });
        }
        return;
      }
      final file = File(path);
      if (!file.existsSync()) {
        if (mounted) {
          Future<void>.delayed(const Duration(milliseconds: 250), () {
            if (mounted) widget.onReady?.call();
          });
        }
        return;
      }
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      if (img.width > 0 && img.height > 0 && mounted) {
        setState(() {
          _rawW = img.width.toDouble();
          _rawH = img.height.toDouble();
        });
      }
    } catch (_) {}

    if (mounted) {
      Future<void>.delayed(const Duration(milliseconds: 250), () {
        if (mounted) widget.onReady?.call();
      });
    }
  }

  BrandInfo? _findBrand(String name) {
    final q = normalizeBrand(name).toLowerCase();
    for (final b in kAllBrands) {
      if (normalizeBrand(b.name).toLowerCase() == q) return b;
    }
    for (final b in kAllBrands) {
      if (q.contains(b.name.toLowerCase()) ||
          b.name.toLowerCase().contains(q)) {
        return b;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final carModel = widget.capture.carModel;
    final brand = carModel?.brand ?? 'Marque';
    final model = carModel?.model ?? 'Modèle';
    final fullName = '${brand.toUpperCase()} ${model.toUpperCase()}';
    final brandInfo = _findBrand(brand);
    final rarity = CarRarityService.evaluate(
        brand: brand, model: model, variant: widget.variant);
    final countryCode = brandInfo?.countryCode ?? rarity.countryCode;

    return SizedBox(
      width: _cardW,
      height: _cardH,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_kRadius),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            gradient: rarity.cardBgGradient,
            borderRadius: BorderRadius.circular(_kRadius),
            boxShadow: [
              BoxShadow(
                color: rarity.borderGradient.colors[1].withValues(alpha: 0.55),
                blurRadius: 36,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ── RANGÉE PRINCIPALE : Photo | Stats ───────────────────────
              Padding(
                padding: const EdgeInsets.only(
                    top: _kGap, left: _kGap, right: _kGap),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Photo — Hauteur exacte _kPanelH, coins arrondis (Outer - Gap = 16px)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(_kPhotoR),
                      child: SizedBox(
                        width: _photoW,
                        height: _kPanelH,
                        child: Image.file(
                          File(widget.capture.imagePath),
                          width: _photoW,
                          height: _kPanelH,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: _photoW,
                            height: _kPanelH,
                            color: Colors.white10,
                            child: const Icon(Icons.broken_image,
                                color: Colors.white30, size: 48),
                          ),
                        ),
                      ),
                    ),

                    if (widget.showStats) const SizedBox(width: _kGap),

                    // Panneau d'informations — TOUJOURS _kInfoW × _kPanelH
                    if (widget.showStats)
                      SizedBox(
                        width: _kInfoW,
                        height: _kPanelH,
                        child: _buildInfoPanel(rarity, brandInfo, countryCode),
                      ),
                  ],
                ),
              ),

              // ── NOM DE LA VOITURE EN BAS DE CARTE ───────────────────────
              const SizedBox(height: _kGap),
              SizedBox(
                width: _cardW,
                height: _kNameH,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _kGap),
                    child: Text(
                      widget.showName ? fullName : 'CARDEX',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppFonts.redHat(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Panneau droit : Rangée OVR/logos + 3×2 grille de stats
  Widget _buildInfoPanel(
      CarRarityInfo rarity, BrandInfo? brandInfo, String countryCode) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Rangée OVR + logos (largeur exacte _kInfoW = 280.0) ───────────
        SizedBox(
          width: _kInfoW,
          height: _kTopH,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Note OVR géante
              Text(
                '${rarity.overallRating}',
                style: AppFonts.redHat(
                  fontSize: 58,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  height: 1.0,
                ),
              ),
              const SizedBox(width: 8),

              // Logo Marque
              if (brandInfo != null)
                BrandLogo(
                    logoUrl: brandInfo.logoUrl,
                    name: brandInfo.name,
                    size: 46,
                    radius: 12),

              const SizedBox(width: 6),

              // Drapeau pays
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 50,
                  height: 46,
                  child:
                      CountryFlagBadge(countryCode: countryCode, fontSize: 38),
                ),
              ),

              // Spacer qui pousse le logo CARDEX tout à droite du panneau (x = 280)
              const Spacer(),

              // Logo CARDEX sans fond, parfaitement aligné à droite avec la seconde colonne de stats
              const CardexAppLogo(size: 38),
            ],
          ),
        ),

        const SizedBox(height: _kGap),

        // ── 3 rangées de 2 cases stats identiques (largeur totale = 132 + 16 + 132 = 280px) ─
        _statRow(rarity.vitScore, 'VITESSE', rarity.accScore, 'ACCÉLÉRATION'),
        const SizedBox(height: _kGap),
        _statRow(rarity.puiScore, 'PUISSANCE', rarity.cylScore, 'CYLINDRÉE'),
        const SizedBox(height: _kGap),
        _statRow(rarity.valScore, 'VALEUR', rarity.autScore, 'AUTONOMIE'),
      ],
    );
  }

  Widget _statRow(int v1, String l1, int v2, String l2) => Row(
        children: [
          _statBox(v1, l1),
          const SizedBox(width: _kGap),
          _statBox(v2, l2),
        ],
      );

  Widget _statBox(int value, String label) => Container(
        width: _kStatW,
        height: _kStatH,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$value',
              style: AppFonts.redHat(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: Colors.black,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: Colors.black54,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      );
}

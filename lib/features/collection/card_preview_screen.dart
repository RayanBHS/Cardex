import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/database/car_capture.dart';
import '../../core/models/car_specs.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/repositories/settings_repository.dart';
import '../../core/services/card_collector_cache.dart';
import '../../core/services/car_specs_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/liquid_glass.dart';
import '../settings/ai_provider_screen.dart';
import '../widgets/fifa_collector_card.dart';

/// Écran de la carte collector avec l'interface exacte de la maquette :
/// - Header avec bouton retour rond, pilule centrale "Carte Collector" et bouton partage rond
/// - Aperçu centré de la carte PNG
/// - Bouton inférieur "Générer la fiche technique IA" avec icône étincelles ✨
class CardPreviewScreen extends ConsumerStatefulWidget {
  final CarCapture capture;
  final CarEngineVariant? variant;

  const CardPreviewScreen({
    super.key,
    required this.capture,
    this.variant,
  });

  @override
  ConsumerState<CardPreviewScreen> createState() => _CardPreviewScreenState();
}

class _CardPreviewScreenState extends ConsumerState<CardPreviewScreen> {
  final GlobalKey _cardKey = GlobalKey();
  OverlayEntry? _overlayEntry;

  CarEngineVariant? _activeVariant;
  Uint8List? _pngBytes;
  bool _generating = true;
  bool _showStats = true, _showName = true;
  String? _error;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _activeVariant = widget.variant;
    _checkCacheFirst();
  }

  Future<void> _checkCacheFirst() async {
    final cachedBytes =
        await CardCollectorCache.getCachedCardBytes(widget.capture.id);
    if (cachedBytes != null && mounted) {
      setState(() {
        _pngBytes = cachedBytes;
        _generating = false;
        _statusMessage = null;
      });
    } else {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _insertOverlayAndCapture());
    }
  }

  @override
  void dispose() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    super.dispose();
  }

  void _insertOverlayAndCapture() {
    if (!mounted) return;

    _overlayEntry?.remove();
    _overlayEntry = OverlayEntry(
      builder: (_) => Positioned(
        left: -9999,
        top: 0,
        child: RepaintBoundary(
          key: _cardKey,
          child: Material(
            type: MaterialType.transparency,
            child: FifaCollectorCard(
              capture: widget.capture,
              variant: _activeVariant,
              onReady: _onCardReady,
              showStats: _showStats,
              showName: _showName,
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  /// Appelé par FifaCollectorCard une fois que la photo est chargée
  Future<void> _onCardReady() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;

    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        _setError('Widget introuvable après rendu.');
        return;
      }

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ImageByteFormat.png);

      _overlayEntry?.remove();
      _overlayEntry = null;

      if (!mounted) return;

      final bytes = byteData?.buffer.asUint8List();
      if (bytes != null) {
        if (_showStats && _showName) {
          await CardCollectorCache.saveCachedCardBytes(
              widget.capture.id, bytes);
        }
      }

      setState(() {
        _pngBytes = bytes;
        _generating = false;
        _statusMessage = null;
        if (_pngBytes == null) _error = 'Impossible de convertir en PNG.';
      });
    } catch (e) {
      _overlayEntry?.remove();
      _overlayEntry = null;
      _setError('Erreur de capture : $e');
    }
  }

  void _setError(String msg) {
    if (!mounted) return;
    setState(() {
      _error = msg;
      _generating = false;
      _statusMessage = null;
    });
  }

  Future<void> _customize() async {
    await showModalBottomSheet<void>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => SafeArea(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SwitchListTile(
                      title: const Text('Fiche technique'),
                      value: _showStats,
                      onChanged: (v) => update(() => _showStats = v)),
                  SwitchListTile(
                      title: const Text('Nom du véhicule'),
                      value: _showName,
                      onChanged: (v) => update(() => _showName = v)),
                  FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Appliquer')),
                  const SizedBox(height: 20),
                ]))));
    if (mounted) {
      setState(() => _generating = true);
      _insertOverlayAndCapture();
    }
  }

  Future<void> _share() async {
    final bytes = _pngBytes;
    if (bytes == null) return;

    final carModel = widget.capture.carModel;
    final brand = carModel?.brand ?? 'Marque';
    final model = carModel?.model ?? 'Modele';
    final tmpDir = await getTemporaryDirectory();
    final fileName =
        'CARDEX_${brand}_${model}_Collector.png'.replaceAll('', '_');
    final tmpFile = File('${tmpDir.path}/$fileName');
    await tmpFile.writeAsBytes(bytes);

    if (!mounted) return;
    await Share.shareXFiles(
      [XFile(tmpFile.path, name: fileName, mimeType: 'image/png')],
      text: 'Découvre ma carte collector $brand $model sur CARDEX !',
    );
  }

  /// Régénère immédiatement la carte et les stats via l'IA avec la clé API enregistrée
  Future<void> _regenerateCardWithAi() async {
    var settings = ref.read(aiSettingsProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    var apiKey = await settingsRepo.getApiKey(settings.provider) ?? '';

    if (!mounted) return;

    // Sans cle, la page guidee du fournisseur (obtenir, coller, verifier)
    // remplace l'ancienne fenetre de saisie a l'aveugle.
    if (apiKey.isEmpty) {
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
            builder: (_) => AiProviderScreen(provider: settings.provider)),
      );
      if (ok != true || !mounted) return;
      settings = ref.read(aiSettingsProvider);
      apiKey = await settingsRepo.getApiKey(settings.provider) ?? '';
      if (apiKey.isEmpty || !mounted) return;
    }

    final carModel = widget.capture.carModel;
    final brand = carModel?.brand ?? 'Marque';
    final model = carModel?.model ?? 'Modèle';

    setState(() {
      _generating = true;
      _error = null;
      _statusMessage =
          'Ré-analyse par l\'IA (${settings.provider.displayName})…';
    });

    // Appeler le service IA pour obtenir de nouvelles spécifications fraîches
    final specs = await CarSpecsService.fetchSpecs(
      brand: brand,
      model: model,
      settings: settings,
      apiKey: apiKey,
      forceRefresh: true,
    );

    if (!mounted) return;

    if (specs != null && specs.variants.isNotEmpty) {
      setState(() {
        _activeVariant = specs.variants.first;
        _statusMessage = 'Génération de la carte PNG…';
      });
      _insertOverlayAndCapture();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Carte et statistiques régénérées par l\'IA !'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() {
        _generating = false;
        _statusMessage = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Erreur lors de la régénération par l\'IA. Vérifiez votre connexion/clé API.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final carModel = widget.capture.carModel;
    final brand = carModel?.brand ?? 'Marque';
    final model = carModel?.model ?? 'Modèle';

    final headerIconColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : AppTheme.lightBg,
      body: SafeArea(
        child: Column(
          children: [
            // ── HEADER LIQUID GLASS ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  // Bouton retour rond (verre)
                  LiquidGlassCircle(
                    icon: Icons.chevron_left_rounded,
                    size: 46,
                    iconSize: 27,
                    iconColor: headerIconColor,
                    tooltip: 'Retour',
                    onTap: () => Navigator.of(context).pop(),
                  ),

                  const SizedBox(width: 10),

                  // Pilule centrale "Carte Collector" (Liquid Glass)
                  Expanded(
                    child: LiquidGlassPill(
                      height: 46,
                      padding: EdgeInsets.zero,
                      child: Center(
                        child: Text(
                          'Carte Collector',
                          style: AppFonts.redHat(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: headerIconColor,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Bouton partage rond (verre)
                  LiquidGlassCircle(
                      icon: Icons.tune_rounded,
                      tooltip: 'Personnaliser',
                      onTap: _generating ? null : _customize),
                  const SizedBox(width: 8),
                  LiquidGlassCircle(
                    icon: Icons.ios_share_rounded,
                    size: 46,
                    iconSize: 22,
                    iconColor: headerIconColor,
                    tooltip: 'Partager',
                    onTap: _share,
                  ),
                ],
              ),
            ),

            // ── ZONE CENTRALE (CARTE PNG) ────────────────────────────────────
            Expanded(
              child: Center(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: _generating
                      ? _buildLoading(brand, model, isDark)
                      : _error != null
                          ? _buildError(isDark)
                          : _buildCardImage(),
                ),
              ),
            ),

            // ── ACTION PRINCIPALE : blanc plein, texte noir ──────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: GlassPress(
                onTap: _regenerateCardWithAi,
                scale: 0.97,
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white : Colors.black,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: isDark ? Colors.black : Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Générer la fiche technique',
                        style: AppFonts.redHat(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.black : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading(String brand, String model, bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 56,
          height: 56,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            valueColor: AlwaysStoppedAnimation<Color>(AppTheme.violet),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          _statusMessage ?? 'Génération de la carte…',
          style: AppFonts.redHat(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white70 : const Color(0xB3000000),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '$brand $model',
          style: AppFonts.redHat(
            fontSize: 13,
            color: isDark ? Colors.white38 : const Color(0x61000000),
          ),
        ),
      ],
    );
  }

  Widget _buildError(bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: Colors.redAccent, size: 48),
          const SizedBox(height: 16),
          Text(
            _error ?? 'Erreur inconnue',
            style: TextStyle(
              color: isDark ? Colors.white70 : const Color(0xDD000000),
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _regenerateCardWithAi,
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('Régénérer avec l\'IA'),
          ),
        ],
      ),
    );
  }

  Widget _buildCardImage() {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.memory(
            _pngBytes!,
            fit: BoxFit.contain,
          ),
        ],
      ),
    );
  }
}

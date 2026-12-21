import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/services/private_share.dart';
import 'dart:io';
import 'dart:ui';
import 'package:exif/exif.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/database/car_capture.dart';
import '../../core/models/car_specs.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/repositories/settings_repository.dart';
import '../../core/services/car_specs_service.dart';
import '../../core/services/photo_dimensions.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/liquid_glass.dart';
import '../../core/theme/glass_selector.dart';
import '../brands/brand_detail_screen.dart';
import '../../core/database/brand_achievements_data.dart';
import '../../core/services/brand_achievement_service.dart';
import '../../core/theme/stat_tiles.dart';
import 'capture_sections.dart';
import 'card_preview_screen.dart';

class CollectionDetailScreen extends ConsumerStatefulWidget {
  final List<CarCapture> captures;
  final int initialIndex;
  final String heroTagPrefix;

  const CollectionDetailScreen({
    super.key,
    required this.captures,
    required this.initialIndex,
    required this.heroTagPrefix,
  });

  @override
  ConsumerState<CollectionDetailScreen> createState() =>
      _CollectionDetailScreenState();
}

class _CollectionDetailScreenState
    extends ConsumerState<CollectionDetailScreen> {
  late PageController _pageController;
  late int _currentIndex;
  late CarCapture _capture;
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  bool _isExpanded = false;

  // Car specs state
  CarSpecs? _carSpecs;
  bool _isLoadingSpecs = false;
  int _variantPage = 0;
  final PageController _variantPageController = PageController();
  List<BrandAchievementDef> _captureAchievements = [];

  // Métadonnées EXIF de la photo
  Map<String, IfdTag>? _photoMeta;
  Size? _photoDimensions;

  // Tab actif dans le sélecteur : 0=Voiture, 1=Photo, 2=Carte
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _capture = widget.captures[_currentIndex];
    _pageController = PageController(initialPage: _currentIndex);
    _loadLatestData();
    _sheetController.addListener(_onSheetSizeChanged);
    // Restaurer la fiche technique depuis le cache si elle existe
    _loadCachedSpecsIfAvailable();
    _loadCaptureAchievements();
    _loadPhotoMeta();
  }

  Future<void> _loadPhotoMeta() async {
    final path = _capture.imagePath;
    if (path.startsWith('http')) return; // Pas d'EXIF sur URLs réseau
    final file = File(path);
    if (!await file.exists()) return;
    final dimensions = readPhotoDimensions(file)
        .then<Size?>((size) => size, onError: (Object _) => null);
    Map<String, IfdTag>? tags;
    try {
      tags = await readExifFromBytes(await file.readAsBytes());
    } catch (_) {}
    final size = await dimensions;
    if (mounted && _capture.imagePath == path) {
      setState(() {
        _photoMeta = tags;
        _photoDimensions = size;
      });
    }
  }

  Future<void> _loadCaptureAchievements() async {
    final repo = ref.read(collectionRepositoryProvider);
    final allCaptures = await repo.getAllCaptures();
    final achievements =
        await BrandAchievementService.getForCapture(_capture, allCaptures);
    if (mounted) {
      setState(() {
        _captureAchievements = achievements;
      });
    }
  }

  Future<void> _loadCachedSpecsIfAvailable() async {
    final carModel = _capture.carModel;
    if (carModel == null) return;
    final cached = await CarSpecsService.loadCachedSpecs(
      brand: carModel.brand,
      model: carModel.model,
    );
    if (cached != null && mounted) {
      setState(() {
        _carSpecs = cached;
      });
    }
  }

  Future<void> _fetchCarSpecs({bool forceRefresh = false}) async {
    final carModel = _capture.carModel;
    if (carModel == null) return;

    setState(() {
      _isLoadingSpecs = true;
    });

    // Expand the sheet so user sees the result
    if (_sheetController.isAttached) {
      // Animation d'agrement : le chargement des specs ne l'attend pas.
      unawaited(_sheetController.animateTo(
        0.92,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      ));
    }

    try {
      final settings = ref.read(aiSettingsProvider);
      final settingsRepo = ref.read(settingsRepositoryProvider);
      final apiKey = await settingsRepo.getApiKey(settings.provider) ?? '';

      final specs = await CarSpecsService.fetchSpecs(
        brand: carModel.brand,
        model: carModel.model,
        settings: settings,
        apiKey: apiKey,
        forceRefresh: forceRefresh,
      );

      if (mounted) {
        setState(() {
          _carSpecs = specs;
          _isLoadingSpecs = false;
          _variantPage = 0;
        });
        _variantPageController.jumpToPage(0);
        unawaited(_loadCaptureAchievements());
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingSpecs = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _variantPageController.dispose();
    _sheetController.removeListener(_onSheetSizeChanged);
    _sheetController.dispose();
    super.dispose();
  }

  void _onSheetSizeChanged() {
    if (_sheetController.isAttached) {
      final currentSize = _sheetController.size;
      final expanded = currentSize >= 0.35;
      if (expanded != _isExpanded) {
        setState(() {
          _isExpanded = expanded;
        });
      }
    }
  }

  void _toggleSheet() {
    if (!_sheetController.isAttached) return;
    if (_isExpanded) {
      _sheetController.animateTo(
        0.18,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _sheetController.animateTo(
        0.55,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _loadLatestData() async {
    final repo = ref.read(collectionRepositoryProvider);
    final freshData = await repo.getCaptureById(_capture.id);
    if (freshData != null && mounted) {
      setState(() {
        _capture = freshData;
      });
    }
  }

  String _formatDate(DateTime date) {
    final months = [
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year} à ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  /// Construit le nom de fichier de partage au format :
  /// MARQUE-VOITURE_Modele-de-la-voiture.jpg
  String _buildShareFileName() {
    final carModel = _capture.carModel;
    if (carModel == null) return 'voiture.jpg';

    // Normalise : majuscules, espaces → tirets, caractères spéciaux supprimés
    String normalize(String s) {
      return s
          .trim()
          .replaceAll(RegExp(r'[^\w\s-]'), '')
          .replaceAll(RegExp(r'\s+'), '-');
    }

    final brand = normalize(carModel.brand).toUpperCase();
    final model = normalize(carModel.model);
    return '${brand}_$model.jpg';
  }

  Future<void> _shareCapture() async {
    final imageFile = File(_capture.imagePath);
    if (!imageFile.existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image introuvable pour le partage.')),
      );
      return;
    }

    bool includeName = true;
    bool includeLocation = false;
    final confirmed = await showModalBottomSheet<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => SafeArea(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ListTile(
                      title: Text('Partager cette photo',
                          style: AppFonts.redHat(fontWeight: FontWeight.w800))),
                  SwitchListTile(
                      title: const Text('Nom du véhicule'),
                      value: includeName,
                      onChanged: (v) => update(() => includeName = v)),
                  SwitchListTile(
                      title: const Text('Lieu dans le message'),
                      subtitle: const Text(
                          'Les métadonnées GPS de la photo sont toujours retirées.'),
                      value: includeLocation,
                      onChanged: (v) => update(() => includeLocation = v)),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Partager')),
                  const SizedBox(height: 20),
                ]))));
    if (confirmed != true) return;
    try {
      // Copier l'image avec le bon nom dans le dossier temporaire
      final tmpDir = await getTemporaryDirectory();
      final fileName = includeName ? _buildShareFileName() : 'cardex_photo.jpg';
      final tmpFile = File('${tmpDir.path}/$fileName');
      await tmpFile.writeAsBytes(
          await compute(privateShareJpeg, await imageFile.readAsBytes()));

      await Share.shareXFiles(
        [XFile(tmpFile.path, name: fileName, mimeType: 'image/jpeg')],
        text: [
          if (includeName)
            '${_capture.carModel?.brand ?? ''} ${_capture.carModel?.model ?? ''}',
          if (includeLocation) _capture.locationName ?? ''
        ].where((s) => s.isNotEmpty).join(' · '),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors du partage : $e')),
        );
      }
    }
  }

  Future<void> _deleteCapture() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer de la collection'),
        content: const Text(
            'Voulez-vous vraiment supprimer cette photo de votre bibliothèque ? Vous pourrez la restaurer depuis la corbeille.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Supprimer',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final repo = ref.read(collectionRepositoryProvider);
      await repo.moveToTrash(_capture);
      if (mounted) {
        Navigator.of(context).pop(); // Retour à la galerie
      }
    }
  }

  void _showEditSheet() {
    final brandController =
        TextEditingController(text: _capture.carModel?.brand ?? '');
    final modelController =
        TextEditingController(text: _capture.carModel?.model ?? '');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Modifier les détails',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text('MARQUE',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: brandController,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.04),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 16),
              const Text('MODÈLE',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: modelController,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.04),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    final brand = brandController.text.trim();
                    final model = modelController.text.trim();
                    if (brand.isNotEmpty && model.isNotEmpty) {
                      // Supprimer le cache de l'ancien modèle si la voiture change
                      final oldModel = _capture.carModel;
                      if (oldModel != null &&
                          (oldModel.brand != brand ||
                              oldModel.model != model)) {
                        await CarSpecsService.clearCachedSpecs(
                          brand: oldModel.brand,
                          model: oldModel.model,
                        );
                      }

                      final repo = ref.read(collectionRepositoryProvider);
                      await repo.updateCaptureModel(_capture.id, brand, model);
                      await _loadLatestData();
                      // Invalider la fiche technique si le modèle a changé
                      if (!context.mounted) return;
                      setState(() {
                        _carSpecs = null;
                      });
                      Navigator.of(context).pop();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Enregistrer',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final carModel = _capture.carModel;

    return Scaffold(
      backgroundColor: Colors.black, // Fond noir galerie premium
      body: Stack(
        children: [
          // 1. Photo entière en arrière-plan — PhotoViewGallery :
          //    • zoom contain → cover progressif (bords noirs disparaissent)
          //    • pan strictement dans les pixels de l'image (comportement
          //      identique Samsung Gallery / Apple Photos)
          Positioned.fill(
            child: PhotoViewGallery.builder(
              pageController: _pageController,
              itemCount: widget.captures.length,
              scrollPhysics: const ClampingScrollPhysics(),
              backgroundDecoration: const BoxDecoration(color: Colors.black),
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                  _capture = widget.captures[index];
                  _photoMeta = null;
                  _photoDimensions = null;
                  _carSpecs = null;
                  _isLoadingSpecs = false;
                  _variantPage = 0;
                  if (_capture.latitude == null || _capture.longitude == null) {
                    if (_selectedTab == 2) _selectedTab = 0;
                  }
                });
                _loadLatestData();
                _loadCachedSpecsIfAvailable();
                _loadCaptureAchievements();
                // Sans cela, l'onglet Photo affiche les EXIF de la capture
                // precedente apres un balayage.
                _loadPhotoMeta();
              },
              builder: (BuildContext context, int index) {
                final capture = widget.captures[index];
                final heroTag = '${widget.heroTagPrefix}${capture.id}';
                final isNetwork = capture.imagePath.startsWith('http');
                final ImageProvider imgProvider = isNetwork
                    ? NetworkImage(capture.imagePath)
                    : FileImage(File(capture.imagePath)) as ImageProvider;
                return PhotoViewGalleryPageOptions(
                  imageProvider: imgProvider,
                  heroAttributes: PhotoViewHeroAttributes(tag: heroTag),
                  // contain au zoom min → l'image grossit, bords noirs disparaissent
                  minScale: PhotoViewComputedScale.contained,
                  maxScale: PhotoViewComputedScale.covered * 5.0,
                  initialScale: PhotoViewComputedScale.contained,
                  filterQuality: FilterQuality.high,
                );
              },
              loadingBuilder: (context, event) => const Center(
                child: CircularProgressIndicator(
                  color: Colors.white24,
                  strokeWidth: 2,
                ),
              ),
            ),
          ),

          // 2. En-tete flottant : pastilles de verre au-dessus de la photo
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 16,
            right: 16,
            child: Row(
              children: [
                LiquidGlassCircle(
                  icon: Icons.chevron_left_rounded,
                  iconSize: 26,
                  tooltip: 'Retour',
                  onTap: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                LiquidGlassCircle(
                  icon: _isExpanded
                      ? Icons.info_rounded
                      : Icons.info_outline_rounded,
                  size: 40,
                  iconSize: 20,
                  tooltip: 'Informations',
                  onTap: _toggleSheet,
                ),
                const SizedBox(width: 8),
                LiquidGlassCircle(
                  icon: Icons.ios_share_rounded,
                  size: 40,
                  iconSize: 19,
                  tooltip: 'Partager',
                  onTap: _shareCapture,
                ),
                const SizedBox(width: 8),
                LiquidGlassCircle(
                  icon: Icons.style_rounded,
                  size: 40,
                  iconSize: 20,
                  tooltip: 'Carte Collector',
                  onTap: () {
                    final variant =
                        (_carSpecs != null && _carSpecs!.variants.isNotEmpty)
                            ? _carSpecs!.variants[_variantPage.clamp(
                                0, _carSpecs!.variants.length - 1)]
                            : null;
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CardPreviewScreen(
                          capture: _capture,
                          variant: variant,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
                LiquidGlassCircle(
                  icon: Icons.edit_rounded,
                  size: 40,
                  iconSize: 19,
                  tooltip: 'Modifier',
                  onTap: _showEditSheet,
                ),
                const SizedBox(width: 8),
                LiquidGlassCircle(
                  icon: Icons.delete_outline_rounded,
                  size: 40,
                  iconSize: 20,
                  iconColor: AppTheme.danger,
                  tooltip: 'Supprimer',
                  onTap: _deleteCapture,
                ),
              ],
            ),
          ),

          // 3. Slider d'informations en bas (One UI / iOS style)
          Positioned.fill(
            child: DraggableScrollableSheet(
              controller: _sheetController,
              initialChildSize: 0.18,
              minChildSize: 0.08,
              maxChildSize: 0.92,
              expand:
                  false, // Permet aux interactions tactiles de traverser l'espace vide au-dessus
              snap: true, // Glissement magnétique
              snapSizes: const [0.08, 0.18, 0.55, 0.92],
              builder: (context, scrollController) {
                return Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF111113).withValues(alpha: 0.9)
                        : Colors.white.withValues(alpha: 0.92),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(24)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 15,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(24)),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: ListView(
                        controller: scrollController,
                        physics:
                            const AlwaysScrollableScrollPhysics(), // Indispensable pour transmettre le drag au parent
                        // Marge laterale portee par les enfants, pas par le
                        // defilement : la bande de variantes de la fiche
                        // technique doit glisser jusqu'au bord du volet.
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            // Reproduit la largeur pleine que la liste
                            // donnait a chaque enfant.
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Poignée de glissement
                                Center(
                                  child: Container(
                                    width: 36,
                                    height: 4,
                                    margin: const EdgeInsets.only(bottom: 16),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white24
                                          : Colors.black26,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),

                                // Marque et modele (toucher le titre ouvre ou ferme le volet)
                                GestureDetector(
                                  onTap: _toggleSheet,
                                  behavior: HitTestBehavior.opaque,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            GlassPress(
                                              onTap: carModel == null
                                                  ? null
                                                  : () => Navigator.of(context)
                                                          .push(
                                                        MaterialPageRoute<void>(
                                                          builder: (context) =>
                                                              BrandDetailScreen(
                                                                  brandName:
                                                                      carModel
                                                                          .brand),
                                                        ),
                                                      ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    carModel?.brand
                                                            .toUpperCase() ??
                                                        'MARQUE',
                                                    style: AppFonts.redHat(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      letterSpacing: 1.2,
                                                      color:
                                                          AppTheme.ink(isDark)
                                                              .withValues(
                                                                  alpha: 0.6),
                                                    ),
                                                  ),
                                                  Icon(
                                                      Icons
                                                          .chevron_right_rounded,
                                                      size: 16,
                                                      color:
                                                          AppTheme.ink(isDark)
                                                              .withValues(
                                                                  alpha: 0.45)),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              carModel?.model ??
                                                  'Modèle inconnu',
                                              style: AppFonts.redHat(
                                                fontSize: 26,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.8,
                                                height: 1.1,
                                                color: AppTheme.ink(isDark),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      AnimatedRotation(
                                        turns: _isExpanded ? 0.5 : 0,
                                        duration:
                                            const Duration(milliseconds: 260),
                                        child: Icon(
                                          Icons.keyboard_arrow_up_rounded,
                                          size: 26,
                                          color: AppTheme.ink(isDark)
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 20),

                                GroupCard(
                                  children: [
                                    InfoRow(
                                      icon: Icons.calendar_today_rounded,
                                      tint: AppTheme.blue,
                                      title: 'Photographiée le',
                                      value: _formatDate(_capture.date),
                                    ),
                                    if (_capture.locationName != null &&
                                        _capture.locationName!.isNotEmpty)
                                      InfoRow(
                                        icon: Icons.place_rounded,
                                        tint: AppTheme.mint,
                                        title: 'Lieu',
                                        value: _capture.locationName!,
                                      ),
                                    InfoRow(
                                      icon: Icons.verified_rounded,
                                      tint: AppTheme.violet,
                                      title: 'Identification',
                                      value: _capture.manuallyVerified
                                          ? 'Corrigée à la main'
                                          : 'Reconnue à ${(_capture.confidence * 100).toInt()} %',
                                    ),
                                  ],
                                ),

                                if (_captureAchievements.isNotEmpty) ...[
                                  const SizedBox(height: 20),
                                  const GroupTitle('Succès débloqués'),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: _captureAchievements.map((def) {
                                      final rarityColor = switch (def.rarity) {
                                        AchievementRarity.common =>
                                          AppTheme.mint,
                                        AchievementRarity.rare => AppTheme.blue,
                                        AchievementRarity.epic =>
                                          AppTheme.violet,
                                        AchievementRarity.legendary =>
                                          AppTheme.amber,
                                      };
                                      return GlassPress(
                                        onTap: () => Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (context) =>
                                                BrandDetailScreen(
                                                    brandName: def.brandName),
                                          ),
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: rarityColor.withValues(
                                                alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(AppIcons.forEmoji(def.emoji),
                                                  size: 15, color: rarityColor),
                                              const SizedBox(width: 6),
                                              Text(
                                                def.title,
                                                style: AppFonts.redHat(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.ink(isDark),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],

                                const SizedBox(height: 24),

                                // ── Sélecteur d'onglets ──────────────────────────────
                                _buildTabSelector(isDark),
                                const SizedBox(height: 20),
                              ],
                            ),
                          ),

                          // ── Contenu des onglets ─────────────────────────────
                          // Tous construits des l'ouverture (seul l'actif est
                          // visible) : la carte charge ses tuiles en avance au
                          // lieu d'apparaitre vide quand on change d'onglet.
                          Visibility(
                            visible: _selectedTab == 0,
                            maintainState: true,
                            child: _buildSpecsSection(isDark),
                          ),
                          Visibility(
                            visible: _selectedTab == 1,
                            maintainState: true,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              child: CapturePhotoMeta(
                                  capture: _capture, meta: _photoMeta,
                                  dimensions: _photoDimensions),
                            ),
                          ),
                          Visibility(
                            visible: _selectedTab == 2,
                            maintainState: true,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              child: CaptureMapSection(capture: _capture),
                            ),
                          ),

                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // TAB SELECTOR
  // ═══════════════════════════════════════════════════

  Widget _buildTabSelector(bool isDark) {
    final hasLocation = _capture.latitude != null && _capture.longitude != null;

    if (!hasLocation && _selectedTab == 2) {
      _selectedTab = 0;
    }

    return GlassSelector<int>(
      value: _selectedTab,
      height: 46,
      onChanged: (tab) => setState(() => _selectedTab = tab),
      items: [
        const GlassSelectorItem(0, 'Voiture'),
        const GlassSelectorItem(1, 'Photo'),
        if (hasLocation) const GlassSelectorItem(2, 'Carte'),
      ],
    );
  }

  // ═══════════════════════════════════════════════════
  // SPECS SECTION
  // ═══════════════════════════════════════════════════

  /// Marge laterale de l'onglet, posee ici et non par le volet : la bande de
  /// variantes doit pouvoir defiler jusqu'au bord.
  static const _sheetInset = EdgeInsets.symmetric(horizontal: 24);

  Widget _buildSpecsSection(bool isDark) {
    if (_isLoadingSpecs) {
      return Padding(padding: _sheetInset, child: _buildSpecsLoading(isDark));
    }
    if (_carSpecs != null) {
      return _buildSpecsCards(isDark, _carSpecs!);
    }
    return Padding(padding: _sheetInset, child: _buildSpecsButton(isDark));
  }

  Widget _buildSpecsButton(bool isDark) {
    final carModel = _capture.carModel;
    final hasAi = carModel != null;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: hasAi ? _fetchCarSpecs : null,
        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
        label: const Text('Générer la fiche technique'),
      ),
    );
  }

  Widget _buildSpecsLoading(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
                strokeWidth: 2.5, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(height: 12),
          Text(
            'Interrogation de l\'IA...',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : Colors.black54,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecsCards(bool isDark, CarSpecs specs) {
    final variants = specs.variants;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Badge fournisseur IA (si disponible) ──────────────────────
        if (specs.provider != null && specs.provider!.isNotEmpty) ...[
          Padding(
            padding: _sheetInset,
            child: _buildProviderBadge(specs.provider),
          ),
          const SizedBox(height: 12),
        ],

        // ── Tab selector (si plusieurs variantes) ────────────────────────
        if (variants.length > 1) ...[
          SizedBox(
            height: 32,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              // Les 8px de marge de la derniere pastille completent les 16
              // d'ici pour retomber sur les 24 des autres sections.
              padding: const EdgeInsets.only(left: 24, right: 16),
              itemCount: variants.length,
              itemBuilder: (_, i) {
                final selected = i == _variantPage;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _variantPage = i;
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      variants[i].name,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: selected
                            ? Theme.of(context).colorScheme.onPrimary
                            : Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],

        // ── Carte variante sélectionnée ──────────────────────────────────
        Padding(
          padding: _sheetInset,
          child: _buildVariantCard(isDark, variants[_variantPage]),
        ),

        // ── Bouton régénérer la description ──────────────────────────────
        const SizedBox(height: 16),
        Padding(
          padding: _sheetInset,
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _fetchCarSpecs(forceRefresh: true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text(
                'Régénérer la description',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVariantCard(bool isDark, CarEngineVariant variant) {
    final ink = AppTheme.ink(isDark);

    final stats = <StatTileData>[
      if (variant.power != null)
        StatTileData(
            icon: Icons.bolt_rounded,
            tint: AppTheme.amber,
            label: 'Puissance',
            value: variant.power!),
      if (variant.zeroToHundred != null)
        StatTileData(
            icon: Icons.timer_rounded,
            tint: AppTheme.pink,
            label: '0 à 100 km/h',
            value: variant.zeroToHundred!),
      if (variant.topSpeed != null)
        StatTileData(
            icon: Icons.speed_rounded,
            tint: AppTheme.blue,
            label: 'Vitesse max',
            value: variant.topSpeed!),
      if (variant.weight != null)
        StatTileData(
            icon: Icons.scale_rounded,
            tint: AppTheme.mint,
            label: 'Poids',
            value: variant.weight!),
      if (variant.displacement != null)
        StatTileData(
            icon: Icons.settings_rounded,
            tint: AppTheme.violet,
            label: 'Cylindrée',
            value: variant.displacement!),
      if (variant.range != null)
        StatTileData(
            icon: Icons.battery_charging_full_rounded,
            tint: AppTheme.mint,
            label: 'Autonomie',
            value: variant.range!),
    ];

    final details = <Widget>[
      if (variant.fuelType != null)
        InfoRow(
            icon: Icons.local_gas_station_rounded,
            tint: AppTheme.amber,
            title: 'Énergie',
            value: variant.fuelType!),
      if (variant.releaseYear != null && variant.releaseYear!.isNotEmpty)
        InfoRow(
            icon: Icons.event_rounded,
            tint: AppTheme.blue,
            title: 'Commercialisation',
            value: variant.releaseYear!),
      if (variant.launchPrice != null)
        InfoRow(
            icon: Icons.sell_rounded,
            tint: AppTheme.pink,
            title: 'Prix de lancement',
            value: variant.launchPrice!),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          variant.name,
          style: AppFonts.redHat(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: ink,
          ),
        ),
        if (variant.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            variant.description,
            style: AppFonts.redHat(
              fontSize: 14.5,
              height: 1.55,
              fontWeight: FontWeight.w500,
              color: ink.withValues(alpha: 0.78),
            ),
          ),
        ],
        if (stats.isNotEmpty) ...[
          const SizedBox(height: 18),
          StatTileGrid(tiles: stats),
        ],
        if (details.isNotEmpty) ...[
          const SizedBox(height: 12),
          GroupCard(children: details),
        ],
      ],
    );
  }

  Widget _buildProviderBadge(String? providerName) {
    if (providerName == null || providerName.isEmpty) {
      return const SizedBox.shrink();
    }

    const names = {
      'gemini': 'Gemini',
      'claude': 'Claude',
      'openai': 'OpenAI',
      'groq': 'Groq',
      'mistral': 'Mistral',
      'grok': 'Grok',
      'openrouter': 'OpenRouter',
      'deepseek': 'DeepSeek',
      'qwen': 'Qwen',
    };
    final name =
        names[providerName.toLowerCase()] ?? providerName.toUpperCase();
    final ink = Theme.of(context).colorScheme.primary;

    // Source de l'analyse : une simple capsule neutre, sans couleur de marque.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        name,
        style: AppFonts.redHat(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: ink.withValues(alpha: 0.58),
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

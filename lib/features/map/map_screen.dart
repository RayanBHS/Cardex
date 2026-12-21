import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../../core/database/car_capture.dart';
import '../../core/providers/location_provider.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/theme/liquid_glass.dart';
import '../collection/collection_detail_screen.dart';
import '../widgets/car_image.dart';
import '../widgets/osm_attribution.dart';
import 'map_layers.dart';
import 'photo_map_layer.dart';

/// Captures de la collection pour la carte.
///
/// Indispensable de le garder hors du `build()` : la selection d'un marqueur
/// et le changement de filtre passent par setState, et un Future construit
/// dans build() relancerait une lecture complete de la base a chaque tap.
final mapCapturesProvider =
    FutureProvider.autoDispose<List<CarCapture>>((ref) async {
  final repo = ref.watch(collectionRepositoryProvider);
  return repo.getAllCaptures();
});

class MapScreen extends ConsumerStatefulWidget {
  /// Point de depart, quand on arrive depuis la carte de l'accueil.
  final LatLng? initialCenter;
  final double? initialZoom;

  const MapScreen({super.key, this.initialCenter, this.initialZoom});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final MapController _mapController = MapController();
  String _selectedBrandFilter = 'all';
  CarCapture? _selectedCapture;
  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  static const LatLng _defaultCenter = LatLng(48.8566, 2.3522);

  LatLng _getCaptureCoordinates(CarCapture capture) {
    return LatLng(capture.latitude!, capture.longitude!);
  }

  @override
  Widget build(BuildContext context) {
    final capturesAsync = ref.watch(mapCapturesProvider);
    final userPosition = ref.watch(userPositionProvider).valueOrNull;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      body: capturesAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: textColor, strokeWidth: 2),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Impossible de charger la carte : $error',
              textAlign: TextAlign.center,
              style: AppFonts.redHat(color: textColor.withValues(alpha: 0.58)),
            ),
          ),
        ),
        data: (allCaptures) {
          final geolocatedCaptures = allCaptures
              .where((c) => c.latitude != null && c.longitude != null)
              .toList();

          final brandSet = <String>{};
          for (final c in geolocatedCaptures) {
            final brand = normalizeBrand(c.carModel?.brand ?? '');
            if (brand.isNotEmpty) brandSet.add(brand);
          }
          final availableBrands = brandSet.toList()..sort();

          final filteredCaptures = _selectedBrandFilter == 'all'
              ? geolocatedCaptures
              : geolocatedCaptures.where((c) {
                  final brand = normalizeBrand(c.carModel?.brand ?? '');
                  return brand.toLowerCase() ==
                      _selectedBrandFilter.toLowerCase();
                }).toList();

          // Autour de l'utilisateur d'abord, sinon sur ses captures.
          final initialCenter = widget.initialCenter ??
              userPosition ??
              (filteredCaptures.isNotEmpty
                  ? _getCaptureCoordinates(filteredCaptures.first)
                  : _defaultCenter);

          final count = filteredCaptures.length;
          return RepaintBoundary(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: initialCenter,
                    initialZoom: widget.initialZoom ?? 13.0,
                    initialCameraFit: filteredCaptures.isEmpty
                        ? null
                        : CameraFit.coordinates(
                            coordinates: filteredCaptures
                                .map(_getCaptureCoordinates)
                                .toList(),
                            padding: EdgeInsets.fromLTRB(
                                40,
                                MediaQuery.paddingOf(context).top + 150,
                                40,
                                bottomPadding + 160),
                            maxZoom: 16,
                          ),
                    backgroundColor: MapLayers.background(isDark),
                    maxZoom: 18.0,
                    minZoom: 0.0,
                    onTap: (_, __) {
                      setState(() => _selectedCapture = null);
                    },
                  ),
                  children: [
                    MapLayers.tiles(isDark),
                    if (userPosition != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: userPosition,
                            width: UserPositionDot.size,
                            height: UserPositionDot.size,
                            child: const UserPositionDot(),
                          ),
                        ],
                      ),
                    PhotoMapLayer(
                      controller: _mapController,
                      captures: filteredCaptures,
                      selectedId: _selectedCapture?.id,
                      onSelected: (capture) =>
                          setState(() => _selectedCapture = capture),
                    ),
                  ],
                ),

                // ── En-tete flottant ─────────────────────────────────────────
                // La bande occupe toute la largeur : la marge de 16 est portee
                // par chaque enfant, sinon la liste de filtres se ferait
                // trancher net a 16px du bord au lieu de defiler jusqu'au bord.
                Positioned(
                  top: MediaQuery.of(context).padding.top + 10,
                  left: 0,
                  right: 0,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            if (canPop) ...[
                              LiquidGlassCircle(
                                icon: Icons.chevron_left_rounded,
                                iconSize: 26,
                                tooltip: 'Retour',
                                onTap: () => Navigator.of(context).pop(),
                              ),
                              const SizedBox(width: 10),
                            ],
                            LiquidGlassPill(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 18),
                              // Centre : sans lui, la rangee alignee sur la
                              // ligne de base se collait en haut de la capsule.
                              child: Center(
                                widthFactor: 1,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      'Carte',
                                      style: AppFonts.redHat(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                        color: textColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$count voiture${count > 1 ? 's' : ''}',
                                      style: AppFonts.redHat(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            textColor.withValues(alpha: 0.58),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (availableBrands.isNotEmpty)
                        SizedBox(
                          height: 38,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            // A droite, les 8px de marge de la derniere pastille
                            // completent les 8 d'ici : la bande respire pareil
                            // des deux cotes.
                            padding: const EdgeInsets.only(left: 16, right: 8),
                            children: [
                              _buildFilterChip(
                                label: 'Toutes',
                                isSelected: _selectedBrandFilter == 'all',
                                onTap: () => setState(() {
                                  _selectedBrandFilter = 'all';
                                  _selectedCapture = null;
                                }),
                                isDark: isDark,
                              ),
                              ...availableBrands.map((b) => _buildFilterChip(
                                    label: b,
                                    isSelected:
                                        _selectedBrandFilter.toLowerCase() ==
                                            b.toLowerCase(),
                                    onTap: () => setState(() {
                                      _selectedBrandFilter = b;
                                      _selectedCapture = null;
                                    }),
                                    isDark: isDark,
                                  )),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                if (geolocatedCaptures.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: GlassSurface(
                        borderRadius: BorderRadius.circular(22),
                        padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_off_rounded,
                                size: 28, color: textColor),
                            const SizedBox(height: 14),
                            Text(
                              'Aucune voiture sur la carte',
                              textAlign: TextAlign.center,
                              style: AppFonts.redHat(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Les photos prises avec la localisation activée apparaissent ici.',
                              textAlign: TextAlign.center,
                              style: AppFonts.redHat(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: textColor.withValues(alpha: 0.58),
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // ── Crédit OpenStreetMap (obligatoire, licence ODbL) ─────────
                // En bas a gauche : la fiche preview s'arrete a 95px du bas,
                // le bouton de recentrage est a droite. Rien ne se chevauche.
                Positioned(
                  left: 12,
                  bottom: 10 + bottomPadding,
                  child: const OsmAttribution(),
                ),

                // ── Recentrage : sur l'utilisateur, a defaut sur ses voitures ──
                if (userPosition != null || filteredCaptures.isNotEmpty)
                  Positioned(
                    right: 16,
                    bottom: 120 + bottomPadding,
                    child: LiquidGlassCircle(
                      icon: Icons.near_me_rounded,
                      iconSize: 20,
                      tooltip: 'Recentrer',
                      onTap: () {
                        final center = userPosition ??
                            _getCaptureCoordinates(filteredCaptures.first);
                        _mapController.move(center, 14.0);
                      },
                    ),
                  ),

                if (_selectedCapture != null)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 95 + bottomPadding,
                    child: _buildPreviewCard(
                      context,
                      isDark,
                      _selectedCapture!,
                      geolocatedCaptures,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Filtre de marque : verre leger au repos, blanc plein quand retenu.
  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final base = isDark ? Colors.white : Colors.black;
    final text = Text(
      label,
      style: AppFonts.redHat(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: isSelected
            ? (isDark ? Colors.black : Colors.white)
            : base.withValues(alpha: 0.85),
      ),
    );
    const padding = EdgeInsets.symmetric(horizontal: 16);

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GlassPress(
        onTap: onTap,
        child: isSelected
            ? Container(
                padding: padding,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: text,
              )
            : GlassSurface(
                tone: GlassTone.leger,
                padding: padding,
                child: Center(widthFactor: 1, child: text),
              ),
      ),
    );
  }

  Widget _buildPreviewCard(
    BuildContext context,
    bool isDark,
    CarCapture capture,
    List<CarCapture> allCaptures,
  ) {
    final carModel = capture.carModel;
    final brand = carModel?.brand ?? 'Marque';
    final model = carModel?.model ?? 'Modèle';
    final textColor = isDark ? Colors.white : Colors.black87;

    void open() {
      final fullIndex = allCaptures.indexWhere((c) => c.id == capture.id);
      if (fullIndex == -1) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => CollectionDetailScreen(
            captures: allCaptures,
            initialIndex: fullIndex,
            heroTagPrefix: 'map_preview_hero_',
          ),
        ),
      );
    }

    return LiquidGlassContainer(
      borderRadius: 22,
      padding: const EdgeInsets.all(10),
      onTap: open,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child:
                CarImage(imagePath: capture.imagePath, width: 68, height: 68),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$brand $model',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.redHat(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  capture.locationName ?? 'Lieu inconnu',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.redHat(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textColor.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '${capture.date.day}/${capture.date.month}/${capture.date.year}',
                  style: AppFonts.redHat(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: textColor.withValues(alpha: 0.58),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? Colors.white : Colors.black,
            ),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: isDark ? Colors.black : Colors.white,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

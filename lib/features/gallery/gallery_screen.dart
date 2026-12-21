import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../collection/collection_detail_screen.dart';
import '../map/map_layers.dart';
import '../map/map_screen.dart';
import '../navigation/main_navigation_screen.dart';
import '../widgets/osm_attribution.dart';
import 'gallery_viewmodel.dart';
import 'gallery_timeline.dart';
import 'organize_screen.dart';
import '../../core/theme/liquid_glass.dart';
import '../../core/database/car_capture.dart';
import '../../core/providers/location_provider.dart';
import '../../core/providers/settings_provider.dart';

class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();

  bool _isSearching = false;

  static const LatLng _defaultCenter = LatLng(48.8566, 2.3522);
  static const double _heroZoom = 14;

  /// Rayon dans lequel une capture compte comme « autour de vous ».
  static const double _nearbyMeters = 5000;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  String _formatGroupDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final compareDate = DateTime(date.year, date.month, date.day);

    if (compareDate == today) {
      return "Aujourd'hui";
    } else if (compareDate == yesterday) {
      return 'Hier';
    } else {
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
      return '${date.day} ${months[date.month - 1]} ${date.year}';
    }
  }

  void _toggleSearch(bool enable) {
    setState(() {
      _isSearching = enable;
      if (!enable) {
        _searchController.clear();
        ref.read(galleryViewModelProvider.notifier).search('');
        _searchFocusNode.unfocus();
      }
    });

    if (enable) {
      Future<void>.delayed(const Duration(milliseconds: 80), () {
        if (mounted) _searchFocusNode.requestFocus();
      });
    }
  }

  void _openCapture(CarCapture capture, List<CarCapture> all, String prefix) {
    final initialIndex = all.indexOf(capture);
    Navigator.of(context)
        .push(
      MaterialPageRoute<void>(
        builder: (context) => CollectionDetailScreen(
          captures: all,
          initialIndex: initialIndex >= 0 ? initialIndex : 0,
          heroTagPrefix: prefix,
        ),
      ),
    )
        .then((_) {
      ref.invalidate(mapCapturesProvider);
      ref.read(galleryViewModelProvider.notifier).loadCaptures();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(galleryViewModelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final topInset = MediaQuery.of(context).padding.top;

    ref.listen<int>(searchFocusTriggerProvider, (previous, next) {
      if (next > (previous ?? 0)) _toggleSearch(true);
    });

    final List<CarCapture> allSortedCaptures = state.maybeWhen(
      data: (list) => list,
      orElse: () => [],
    );

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              // En recherche, la carte s'efface : on cherche dans la liste.
              if (_isSearching)
                SliverToBoxAdapter(child: SizedBox(height: topInset + 74))
              else
                SliverToBoxAdapter(
                    child: _buildMapHero(allSortedCaptures, isDark)),

              state.when(
                loading: () => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                        color: textColor, strokeWidth: 2),
                  ),
                ),
                error: (err, stack) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      'Erreur de chargement de la collection.',
                      style: AppFonts.redHat(
                          color: textColor.withValues(alpha: 0.58)),
                    ),
                  ),
                ),
                data: (captures) {
                  if (captures.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(isDark),
                    );
                  }

                  return SliverMainAxisGroup(slivers: [
                    GalleryTimeline(
                        captures: captures,
                        dateLabel: _formatGroupDate,
                        onOpen: (capture) =>
                            _openCapture(capture, captures, 'gallery_hero_')),
                    SliverToBoxAdapter(
                        child: SizedBox(
                            height: DockMetrics.reserved(context) + 32)),
                  ]);
                },
              ),
            ],
          ),

          // ── En-tete flottant : le contenu defile dessous ──────────────────
          Positioned(
            top: topInset + 10,
            left: 16,
            right: 16,
            child: _buildHeader(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    final textColor = isDark ? Colors.white : Colors.black;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: const Cubic(0.16, 1, 0.3, 1),
      switchOutCurve: Curves.easeIn,
      child: _isSearching
          ? Row(
              key: const ValueKey('search'),
              children: [
                Expanded(child: _buildSearchField(isDark)),
                const SizedBox(width: 10),
                LiquidGlassCircle(
                  icon: Icons.close_rounded,
                  tooltip: 'Fermer la recherche',
                  onTap: () => _toggleSearch(false),
                ),
              ],
            )
          : Row(
              key: const ValueKey('title'),
              children: [
                LiquidGlassPill(
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      'Cardex',
                      style: AppFonts.redHat(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                LiquidGlassCircle(
                    icon: Icons.tune_rounded,
                    tooltip: 'Organiser',
                    onTap: () async {
                      await Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const OrganizeScreen()));
                      if (mounted) {
                        ref.invalidate(mapCapturesProvider);
                        await ref
                            .read(galleryViewModelProvider.notifier)
                            .reload();
                      }
                    }),
                const SizedBox(width: 8),
                LiquidGlassCircle(
                  icon: Icons.search_rounded,
                  tooltip: 'Rechercher',
                  onTap: () => _toggleSearch(true),
                ),
              ],
            ),
    );
  }

  Widget _buildSearchField(bool isDark) {
    final textColor = isDark ? Colors.white : Colors.black;
    return LiquidGlassPill(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Icon(Icons.search_rounded,
              size: 18, color: textColor.withValues(alpha: 0.58)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              cursorColor: textColor,
              style: AppFonts.redHat(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
              decoration: InputDecoration(
                hintText: 'Marque, modèle, lieu',
                hintStyle: AppFonts.redHat(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: textColor.withValues(alpha: 0.45),
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: (val) =>
                  ref.read(galleryViewModelProvider.notifier).search(val),
            ),
          ),
        ],
      ),
    );
  }

  // ── Carte d'accueil : le quartier de l'utilisateur et ses prises ────────────
  Widget _buildMapHero(List<CarCapture> captures, bool isDark) {
    final media = MediaQuery.of(context);
    final height = (media.size.height * 0.5).clamp(340.0, 500.0);
    final userPosition = ref.watch(userPositionProvider);
    final textColor = isDark ? Colors.white : Colors.black;
    final bg = Theme.of(context).scaffoldBackgroundColor;

    final geolocated = captures
        .where((c) => c.latitude != null && c.longitude != null)
        .toList();
    final position = userPosition.valueOrNull;

    final center = position ??
        (geolocated.isNotEmpty
            ? LatLng(geolocated.first.latitude!, geolocated.first.longitude!)
            : _defaultCenter);

    const distance = Distance();
    final nearby = position == null
        ? 0
        : geolocated
            .where((c) =>
                distance(position, LatLng(c.latitude!, c.longitude!)) <=
                _nearbyMeters)
            .length;

    final String title;
    final String subtitle;
    if (position != null) {
      title = 'Autour de vous';
      subtitle = nearby == 0
          ? 'Aucune voiture photographiée dans le coin'
          : '$nearby voiture${nearby > 1 ? 's' : ''} photographiée${nearby > 1 ? 's' : ''} à moins de 5 km parmi les photos chargées';
    } else if (userPosition.isLoading) {
      title = 'Autour de vous';
      subtitle = '';
    } else {
      title = 'Vos dernières prises';
      subtitle = 'Activez la localisation pour voir votre quartier';
    }

    void openMap() {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) =>
              MapScreen(initialCenter: center, initialZoom: _heroZoom),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          // Carte figee : un appui ouvre la carte complete, le defilement
          // vertical de l'accueil n'est jamais capture par la carte.
          Positioned.fill(
            child: IgnorePointer(
              child: FlutterMap(
                key: ValueKey(center),
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: _heroZoom,
                  backgroundColor: MapLayers.background(isDark),
                  interactionOptions:
                      const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  MapLayers.tiles(isDark),
                  MarkerLayer(markers: [
                    for (final capture in geolocated.reversed)
                      Marker(
                          point: LatLng(capture.latitude!, capture.longitude!),
                          width: 40,
                          height: 40,
                          child: RepaintBoundary(
                              child:
                                  CaptureMarker(capture: capture, size: 36))),
                    if (position != null)
                      Marker(
                          point: position,
                          width: UserPositionDot.size,
                          height: UserPositionDot.size,
                          child: const UserPositionDot()),
                  ]),
                ],
              ),
            ),
          ),

          // Fondu vers le fond de page : la jonction ne se voit pas.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      bg,
                      bg.withValues(alpha: 0.76),
                      bg.withValues(alpha: 0.0),
                      bg.withValues(alpha: 0.0),
                      bg.withValues(alpha: 0.35),
                    ],
                    stops: const [0.02, 0.24, 0.55, 0.8, 1],
                  ),
                ),
              ),
            ),
          ),

          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: openMap,
            ),
          ),

          Positioned(
            left: 20,
            right: 20,
            bottom: 8,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: AppFonts.redHat(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.9,
                          height: 1.05,
                          color: textColor,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: AppFonts.redHat(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: textColor.withValues(alpha: 0.58),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (position == null && !userPosition.isLoading)
                  LiquidGlassCircle(
                    icon: Icons.near_me_rounded,
                    iconSize: 20,
                    tooltip: 'Me localiser',
                    onTap: () => ref.invalidate(userPositionProvider),
                  )
                else
                  LiquidGlassCircle(
                    icon: Icons.open_in_full_rounded,
                    iconSize: 18,
                    tooltip: 'Ouvrir la carte',
                    onTap: openMap,
                  ),
              ],
            ),
          ),

          // Crédit OpenStreetMap (licence ODbL), discret sous l'en-tete.
          Positioned(
            right: 16,
            top: media.padding.top + 64,
            child: const OsmAttribution(compact: true, collapsible: true),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    final textColor = isDark ? Colors.white : Colors.black;
    return Padding(
      padding:
          EdgeInsets.fromLTRB(20, 24, 20, DockMetrics.reserved(context) + 24),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: textColor.withValues(alpha: 0.2)),
          ),
          child: Text(
            'Aucune voiture pour l\'instant. Touchez l\'appareil photo pour commencer.',
            textAlign: TextAlign.center,
            style: AppFonts.redHat(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textColor.withValues(alpha: 0.58),
              height: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}

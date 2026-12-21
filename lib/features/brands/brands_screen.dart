import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/database/brands_database.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/glass_selector.dart';
import '../../core/theme/liquid_glass.dart';
import '../../core/theme/stat_tiles.dart';
import '../navigation/main_navigation_screen.dart';
import 'brand_detail_screen.dart';
import 'brand_logo.dart';
import 'collection_stats.dart';

/// Provider pour charger la liste des marques réactivement depuis la base.
final brandsProvider = FutureProvider.autoDispose<List<BrandSummary>>((ref) async {
  final repo = ref.watch(collectionRepositoryProvider);
  return repo.getBrandsSummary();
});

enum _View { mine, all, countries, continents }

/// Element d'une liste a plat : un titre de groupe ou une marque.
class _Entry {
  final String? header;
  final String? headerFlag;
  final BrandInfo? brand;
  const _Entry.header(this.header, {this.headerFlag}) : brand = null;
  const _Entry.brand(this.brand)
      : header = null,
        headerFlag = null;
}

class BrandsScreen extends ConsumerStatefulWidget {
  const BrandsScreen({super.key});

  @override
  ConsumerState<BrandsScreen> createState() => _BrandsScreenState();
}

class _BrandsScreenState extends ConsumerState<BrandsScreen> {
  final _searchFocusNode = FocusNode();
  final _searchController = TextEditingController();
  String _query = '';
  _View _view = _View.mine;

  static const _autre = BrandInfo(
    name: 'Autre',
    logoUrl: '',
    countryCode: '?',
    countryName: 'Autre',
    continent: 'Autre',
    isPopular: false,
  );

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _openBrand(String brandName) {
    FocusScope.of(context).unfocus();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => BrandDetailScreen(brandName: brandName)))
        .then((_) {
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      ref.invalidate(collectionStatsProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(collectionStatsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topInset = MediaQuery.of(context).padding.top;

    ref.listen<int>(searchFocusTriggerProvider, (previous, next) {
      if (next > (previous ?? 0)) {
        Future<void>.delayed(const Duration(milliseconds: 100), _searchFocusNode.requestFocus);
      }
    });

    return Scaffold(
      body: Stack(
        children: [
          statsAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: AppTheme.ink(isDark), strokeWidth: 2),
            ),
            error: (err, stack) => const Center(child: Text('Erreur de chargement de la collection.')),
            data: (stats) => _buildContent(stats, isDark, topInset),
          ),
          // En-tete flottant : la recherche, le contenu defile dessous.
          Positioned(
            top: topInset + 10,
            left: 16,
            right: 16,
            child: _buildSearch(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch(bool isDark) {
    final ink = AppTheme.ink(isDark);
    return LiquidGlassPill(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: ink.withValues(alpha: 0.58), size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              focusNode: _searchFocusNode,
              controller: _searchController,
              cursorColor: ink,
              style: AppFonts.redHat(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
              decoration: InputDecoration(
                hintText: 'Rechercher une marque ou un pays',
                hintStyle: AppFonts.redHat(fontSize: 15, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.45)),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          if (_query.isNotEmpty)
            GlassPress(
              onTap: () {
                _searchController.clear();
                setState(() => _query = '');
              },
              child: Icon(Icons.close_rounded, size: 18, color: ink.withValues(alpha: 0.7)),
            ),
        ],
      ),
    );
  }

  Widget _buildContent(CollectionStats stats, bool isDark, double topInset) {
    final counts = {for (final b in stats.brandSummaries) b.brandName.toLowerCase(): b.captureCount};
    int countOf(BrandInfo b) => counts[b.name.toLowerCase()] ?? 0;
    final all = [...kAllBrands, _autre];

    final entries = <_Entry>[];
    Widget? lead; // bloc pose avant la liste (grille, rail…)

    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      final found = all
          .where((b) => b.name.toLowerCase().contains(q) || b.countryName.toLowerCase().contains(q))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      entries.add(_Entry.header('${found.length} résultat${found.length > 1 ? 's' : ''}'));
      entries.addAll(found.map(_Entry.brand));
    } else {
      switch (_view) {
        case _View.mine:
          final mine = all.where((b) => countOf(b) > 0).toList()
            ..sort((a, b) => countOf(b).compareTo(countOf(a)));
          final toDiscover = all.where((b) => b.isPopular && countOf(b) == 0).toList();
          lead = _buildMine(mine, toDiscover, countOf, isDark);
        case _View.all:
          final sorted = List<BrandInfo>.from(all)..sort((a, b) => a.name.compareTo(b.name));
          String? letter;
          for (final b in sorted) {
            final l = b.name.isEmpty ? '#' : b.name[0].toUpperCase();
            final key = RegExp(r'[A-Z]').hasMatch(l) ? l : '#';
            if (key != letter) {
              letter = key;
              entries.add(_Entry.header(key));
            }
            entries.add(_Entry.brand(b));
          }
        case _View.countries:
        case _View.continents:
          final byKey = <String, List<BrandInfo>>{};
          for (final b in all) {
            byKey.putIfAbsent(_view == _View.countries ? b.countryName : b.continent, () => []).add(b);
          }
          final keys = byKey.keys.toList()..sort();
          for (final k in keys) {
            final group = byKey[k]!..sort((a, b) => a.name.compareTo(b.name));
            final owned = group.where((b) => countOf(b) > 0).length;
            entries.add(_Entry.header(
              owned > 0 ? '$k · $owned/${group.length}' : k,
              headerFlag: _view == _View.countries ? group.first.countryCode : null,
            ));
            entries.addAll(group.map(_Entry.brand));
          }
      }
    }

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: topInset + 74)),
        if (_query.isEmpty) SliverToBoxAdapter(child: _buildIntro(stats, isDark)),
        if (lead != null) SliverToBoxAdapter(child: lead),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final e = entries[i];
                if (e.brand == null) return _buildGroupHeader(e.header!, e.headerFlag, isDark);
                return _buildBrandRow(e.brand!, countOf(e.brand!), isDark);
              },
              childCount: entries.length,
            ),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: DockMetrics.reserved(context) + 32)),
      ],
    );
  }

  Widget _buildIntro(CollectionStats stats, bool isDark) {
    final ink = AppTheme.ink(isDark);
    final total = kAllBrands.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              'Collection',
              style: AppFonts.redHat(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1.2, color: ink),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 2),
            child: Text(
              '${stats.uniqueBrandsCount} marque${stats.uniqueBrandsCount > 1 ? 's' : ''} découverte${stats.uniqueBrandsCount > 1 ? 's' : ''} sur $total',
              style: AppFonts.redHat(fontSize: 14, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.58)),
            ),
          ),
          const SizedBox(height: 18),
          StatTileGrid(
            columns: 3,
            gap: 8,
            tiles: [
              StatTileData(
                icon: Icons.directions_car_filled_rounded,
                tint: AppTheme.blue,
                label: 'Marques',
                value: '${stats.uniqueBrandsCount}',
              ),
              StatTileData(
                icon: Icons.photo_camera_rounded,
                tint: AppTheme.pink,
                label: 'Photos',
                value: '${stats.totalPhotosCount}',
              ),
              StatTileData(
                icon: Icons.emoji_events_rounded,
                tint: AppTheme.amber,
                label: 'Succès',
                value: '${stats.completedAchievementsCount}',
              ),
            ],
          ),
          const SizedBox(height: 18),
          GlassSelector<_View>(
            value: _view,
            fontSize: 12.5,
            onChanged: (v) => setState(() => _view = v),
            items: const [
              GlassSelectorItem(_View.mine, 'Les miennes'),
              GlassSelectorItem(_View.all, 'Toutes'),
              GlassSelectorItem(_View.countries, 'Pays'),
              GlassSelectorItem(_View.continents, 'Continents'),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// Vue « Les miennes » : la grille de ses marques, puis celles a decouvrir.
  Widget _buildMine(List<BrandInfo> mine, List<BrandInfo> toDiscover, int Function(BrandInfo) countOf, bool isDark) {
    final ink = AppTheme.ink(isDark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        if (mine.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ink.withValues(alpha: 0.2)),
              ),
              child: Text(
                'Photographiez une voiture : sa marque rejoindra votre collection.',
                textAlign: TextAlign.center,
                style: AppFonts.redHat(fontSize: 13, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.58)),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, c) {
                const gap = 10.0;
                final w = (c.maxWidth - gap) / 2;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final b in mine) SizedBox(width: w, child: _buildOwnedCard(b, countOf(b), isDark)),
                  ],
                );
              },
            ),
          ),
        if (toDiscover.isNotEmpty) ...[
          const SizedBox(height: 26),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: GroupTitle('À découvrir'),
          ),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              // Le rail va d'un bord a l'autre, son contenu part de la marge.
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: toDiscover.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final b = toDiscover[i];
                return GlassPress(
                  onTap: () => _openBrand(b.name),
                  child: Container(
                    width: 96,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        Opacity(
                          opacity: 0.55,
                          child: BrandLogo(logoUrl: b.logoUrl, name: b.name, size: 48),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.redHat(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: ink.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildOwnedCard(BrandInfo b, int count, bool isDark) {
    final ink = AppTheme.ink(isDark);
    return GlassPress(
      onTap: () => _openBrand(b.name),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF17171A) : Colors.black.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrandLogo(logoUrl: b.logoUrl, name: b.name, size: 52, radius: 14),
                const Spacer(),
                CountryFlagBadge(countryCode: b.countryCode, fontSize: 14),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              b.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.redHat(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: ink),
            ),
            const SizedBox(height: 2),
            Text(
              '$count photo${count > 1 ? 's' : ''}',
              style: AppFonts.redHat(fontSize: 12.5, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.58)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupHeader(String text, String? flag, bool isDark) {
    final ink = AppTheme.ink(isDark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
      child: Row(
        children: [
          if (flag != null && flag != '?') ...[
            CountryFlagBadge(countryCode: flag, fontSize: 14),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: AppFonts.redHat(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: ink.withValues(alpha: 0.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandRow(BrandInfo b, int count, bool isDark) {
    final ink = AppTheme.ink(isDark);
    final owned = count > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GlassPress(
        onTap: () => _openBrand(b.name),
        scale: 0.98,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: ink.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              BrandLogo(logoUrl: b.logoUrl, name: b.name, size: 42, radius: 11),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.redHat(fontSize: 15, fontWeight: FontWeight.w700, color: ink),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        CountryFlagBadge(countryCode: b.countryCode, fontSize: 11),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            b.countryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.redHat(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: ink.withValues(alpha: 0.58),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (owned)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '$count',
                    style: AppFonts.redHat(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.onInk(isDark),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 20, color: ink.withValues(alpha: 0.35)),
            ],
          ),
        ),
      ),
    );
  }
}

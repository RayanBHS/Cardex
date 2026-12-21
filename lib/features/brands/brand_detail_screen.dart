import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/database/brands_database.dart';
import '../../core/database/car_model.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/liquid_glass.dart';
import 'brand_logo.dart';
import 'brand_providers.dart';
import '../../core/database/brand_reference_data.dart';
import '../../core/theme/color_halo.dart';
import '../collection/collection_detail_screen.dart';
import '../widgets/car_image.dart';
import '../../core/database/brand_achievements_data.dart';
import '../../core/services/brand_achievement_service.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/repositories/settings_repository.dart';
import '../../core/services/model_grouping_service.dart';


/// Renommage propose par l'IA, en attente de validation par l'utilisateur.
class _ProposedRename {
  final CarModel model;
  final String newName;

  /// Coche par defaut : l'utilisateur decoche ce qu'il refuse.
  bool accepted = true;

  _ProposedRename(this.model, this.newName);
}

/// Renommage applique, avec de quoi le defaire a l'identique.
class _AppliedRename {
  final int captureId;
  final String previousBrand;
  final String previousModel;
  final bool previousManuallyVerified;

  const _AppliedRename({
    required this.captureId,
    required this.previousBrand,
    required this.previousModel,
    required this.previousManuallyVerified,
  });
}

enum _BrandSortOption { defaultSort, dateDesc, alphabetical, year }

class BrandDetailScreen extends ConsumerStatefulWidget {
  final String brandName;

  const BrandDetailScreen({
    super.key,
    required this.brandName,
  });

  @override
  ConsumerState<BrandDetailScreen> createState() => _BrandDetailScreenState();
}

class _BrandDetailScreenState extends ConsumerState<BrandDetailScreen> {
  _BrandSortOption _sortOption = _BrandSortOption.defaultSort;
  bool _isGrouping = false;

  final _scroll = ScrollController();
  bool _titleInHeader = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final show = _scroll.offset > 260;
      if (show != _titleInHeader) setState(() => _titleInHeader = show);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String get brandName => widget.brandName;

  String get _sortOptionLabel {
    switch (_sortOption) {
      case _BrandSortOption.defaultSort:
        return 'Default';
      case _BrandSortOption.dateDesc:
        return 'Date de prise';
      case _BrandSortOption.alphabetical:
        return 'Nom';
      case _BrandSortOption.year:
        return 'Année de sortie';
    }
  }

  String _getBrandFoundationYear(String name, String summary) {
    final cleanName = name.toLowerCase().trim();
    if (kBrandFoundationYears.containsKey(cleanName)) {
      return 'Fondé en ${kBrandFoundationYears[cleanName]}';
    }

    final regexes = [
      RegExp(r'fondé[e]? en ([0-9]{4})', caseSensitive: false),
      RegExp(r'créé[e]? en ([0-9]{4})', caseSensitive: false),
      RegExp(r'founded in ([0-9]{4})', caseSensitive: false),
      RegExp(r'created in ([0-9]{4})', caseSensitive: false),
    ];

    for (final regex in regexes) {
      final match = regex.firstMatch(summary);
      if (match != null && match.groupCount >= 1) {
        final year = match.group(1);
        if (year != null) {
          return 'Fondé en $year';
        }
      }
    }

    return 'Constructeur historique';
  }

  Color _generateBrandColor(String name) {
    final cleanName = name.toLowerCase().trim();
    if (kBrandColors.containsKey(cleanName)) {
      return kBrandColors[cleanName]!;
    }

    // Hachage déterministe pour obtenir une couleur stable et esthétique
    int hash = 0;
    for (int i = 0; i < cleanName.length; i++) {
      hash = cleanName.codeUnitAt(i) + ((hash << 5) - hash);
    }

    final double hue = (hash.abs() % 360).toDouble();
    final double saturation = 0.50 + (hash.abs() % 15) / 100.0;
    final double lightness = 0.40 + (hash.abs() % 15) / 100.0;

    return HSLColor.fromAHSL(1.0, hue, saturation, lightness).toColor();
  }

  Future<void> _launchWikipedia(String brandName) async {
    final String query = Uri.encodeComponent(brandName);
    final Uri url = Uri.parse('https://fr.wikipedia.org/wiki/$query');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        final Uri enUrl = Uri.parse('https://en.wikipedia.org/wiki/$query');
        await launchUrl(enUrl, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final modelsAsync = ref.watch(brandModelsProvider(brandName));
    final summaryAsync = ref.watch(brandSummaryProvider(brandName));
    final achievementsAsync = ref.watch(brandAchievementsProvider(brandName));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final brandInfo = kAllBrands.firstWhere(
      (b) => b.name.toLowerCase() == brandName.toLowerCase(),
      orElse: () => BrandInfo(
        name: brandName,
        logoUrl: '',
        countryCode: '?',
        countryName: 'Autre',
        continent: 'Autre',
        isPopular: false,
      ),
    );

    final topInset = MediaQuery.of(context).padding.top;
    final photoCount = modelsAsync.maybeWhen(
      data: (models) => models.fold<int>(0, (sum, m) => sum + m.captures.length),
      orElse: () => 0,
    );

    return Scaffold(
      body: Stack(
        children: [
          // Halo de la couleur de la marque, en fond de page.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ColorHalo(color: _generateBrandColor(brandName)),
          ),
          Positioned.fill(
            child: SingleChildScrollView(
              controller: _scroll,
              // Aucune marge laterale ici : les bandes de photos horizontales
              // doivent pouvoir defiler jusqu'au bord de l'ecran. Chaque
              // section pose sa propre marge de 20.
              padding: EdgeInsets.only(top: topInset + 64, bottom: 40),
              child: Column(
                children: [
                  _buildHero(context, brandInfo, summaryAsync, photoCount, isDark),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _buildBrandAchievementsSection(context, ref, isDark, achievementsAsync),
                  ),
                  _buildCarsSection(context, modelsAsync, isDark),
                ],
              ),
            ),
          ),
          Positioned(
            top: topInset + 10,
            left: 16,
            right: 16,
            child: _buildFixedHeader(context, isDark, brandInfo),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandAchievementsSection(
      BuildContext context, WidgetRef ref, bool isDark, AsyncValue<List<BrandAchievementResult>> achievementsAsync) {
    return achievementsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (err, stack) => const SizedBox.shrink(),
      data: (achievements) {
        if (achievements.isEmpty) return const SizedBox.shrink();

        final unlockedCount = achievements.where((a) => a.isUnlocked).length;
        final totalCount = achievements.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.emoji_events_rounded, color: AppTheme.amber, size: 20),
                const SizedBox(width: 8),
                Text(
                  'SUCCÈS DE LA MARQUE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$unlockedCount / $totalCount',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: achievements.length,
              itemBuilder: (context, index) {
                final achievement = achievements[index];
                final def = achievement.definition;

                Color rarityColor = Colors.grey;
                String rarityLabel = 'Commun';
                switch (def.rarity) {
                  case AchievementRarity.common:
                    rarityColor = Colors.grey;
                    rarityLabel = 'Commun';
                    break;
                  case AchievementRarity.rare:
                    rarityColor = AppTheme.blue;
                    rarityLabel = 'Rare';
                    break;
                  case AchievementRarity.epic:
                    rarityColor = AppTheme.violet;
                    rarityLabel = 'Épique';
                    break;
                  case AchievementRarity.legendary:
                    rarityColor = AppTheme.amber;
                    rarityLabel = 'Légendaire';
                    break;
                }

                final unlocked = achievement.isUnlocked;

                return Opacity(
                  opacity: unlocked ? 1.0 : 0.6,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: unlocked
                          ? (isDark ? const Color(0xFF1E1E2F) : const Color(0xFFF0EFFF))
                          : (isDark ? const Color(0xFF161616) : const Color(0xFFF8F8FA)),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: unlocked
                            ? rarityColor.withValues(alpha: 0.4)
                            : Colors.transparent,
                        width: unlocked ? 1.5 : 1.0,
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: rarityColor.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(AppIcons.forEmoji(def.emoji), size: 20, color: rarityColor),
                      ),
                      title: Text(
                        def.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            def.description,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: rarityColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              rarityLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: rarityColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      trailing: unlocked
                          ? Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.green,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 14,
                              ),
                            )
                          : Icon(
                              Icons.lock_outline_rounded,
                              color: isDark ? Colors.white24 : Colors.black26,
                              size: 20,
                            ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _buildFixedHeader(BuildContext context, bool isDark, BrandInfo brandInfo) {
    return Row(
      children: [
        LiquidGlassCircle(
          icon: Icons.chevron_left_rounded,
          iconSize: 26,
          tooltip: 'Retour',
          onTap: () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: AnimatedOpacity(
            opacity: _titleInHeader ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Align(
              alignment: Alignment.centerLeft,
              child: LiquidGlassPill(
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    brandInfo.name,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.redHat(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: AppTheme.ink(isDark),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        LiquidGlassCircle(
          icon: Icons.menu_book_rounded,
          iconSize: 20,
          tooltip: 'Ouvrir Wikipédia',
          onTap: () => _launchWikipedia(brandInfo.name),
        ),
      ],
    );
  }

  /// Heros de la marque : grand logo, nom, origine, puis l'histoire.
  Widget _buildHero(
    BuildContext context,
    BrandInfo brandInfo,
    AsyncValue<BrandDescription> summaryAsync,
    int photoCount,
    bool isDark,
  ) {
    final ink = AppTheme.ink(isDark);
    final foundation = summaryAsync.maybeWhen(
      data: (d) => _getBrandFoundationYear(brandInfo.name, d.text),
      orElse: () => null,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 18),
          // Le logo entre en scene : leger zoom et fondu.
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: const Cubic(0.16, 1, 0.3, 1),
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.86 + 0.14 * t, child: child),
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                boxShadow: const [
                  BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.45), blurRadius: 40, offset: Offset(0, 18)),
                ],
              ),
              child: BrandLogo(logoUrl: brandInfo.logoUrl, name: brandInfo.name, size: 132, radius: 34),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            brandInfo.name,
            textAlign: TextAlign.center,
            style: AppFonts.redHat(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.4,
              height: 1.05,
              color: ink,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _heroChip(
                isDark,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CountryFlagBadge(countryCode: brandInfo.countryCode, fontSize: 13),
                    const SizedBox(width: 6),
                    Text(brandInfo.countryName, style: _chipText(ink)),
                  ],
                ),
              ),
              if (foundation != null) _heroChip(isDark, Text(foundation, style: _chipText(ink))),
              if (photoCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '$photoCount photo${photoCount > 1 ? 's' : ''}',
                    style: AppFonts.redHat(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.onInk(isDark)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          summaryAsync.when(
            data: (description) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description.text.isNotEmpty ? description.text : 'Aucune description disponible.',
                  style: AppFonts.redHat(
                    fontSize: 15.5,
                    height: 1.6,
                    fontWeight: FontWeight.w500,
                    color: ink.withValues(alpha: 0.82),
                  ),
                ),
                // La licence CC BY-SA impose de crediter la source et de
                // nommer la licence -- uniquement pour les textes qui en
                // viennent reellement.
                if (description.fromWikipedia) ...[
                  const SizedBox(height: 10),
                  GlassPress(
                    onTap: () => _launchWikipedia(brandInfo.name),
                    child: Text(
                      'Source : Wikipédia, sous licence CC BY-SA',
                      style: AppFonts.redHat(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ink.withValues(alpha: 0.5),
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: ink),
              ),
            ),
            error: (err, stack) => Text(
              'Impossible de charger la description pour le moment.',
              style: AppFonts.redHat(color: ink.withValues(alpha: 0.58), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  TextStyle _chipText(Color ink) =>
      AppFonts.redHat(fontSize: 12.5, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.85));

  Widget _heroChip(bool isDark, Widget child) {
    return GlassSurface(
      tone: GlassTone.leger,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      shadow: const [],
      child: child,
    );
  }

  int _extractYear(String modelName) {
    final regex = RegExp(r'\b(19\d\d|20\d\d)\b');
    final match = regex.firstMatch(modelName);
    if (match != null) {
      return int.tryParse(match.group(1)!) ?? 9999;
    }
    return 9999;
  }

  /// Utilise le `context` du State, jamais un context passe en parametre :
  /// le `mounted` du State ne garantit la validite que du sien.
  Future<void> _organizeModelsWithAi(List<CarModel> models) async {
    if (models.isEmpty) return;

    setState(() => _isGrouping = true);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 12),
            Text('Harmonisation des modeles par l\'IA...'),
          ],
        ),
        duration: Duration(seconds: 25),
      ),
    );

    try {
      final rawNames = models.map((m) => m.model).toList();
      final settings = ref.read(aiSettingsProvider);
      final settingsRepo = ref.read(settingsRepositoryProvider);
      final apiKey = await settingsRepo.getApiKey(settings.provider) ?? '';

      final mapping = await ModelGroupingService.groupModels(
        brand: brandName,
        rawModelNames: rawNames,
        settings: settings,
        apiKey: apiKey,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (mapping == null || mapping.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d\'harmoniser les modeles.')),
        );
        return;
      }

      // Ne retenir que les vrais renommages.
      final proposals = <_ProposedRename>[];
      for (final model in models) {
        final newName = mapping[model.model]?.trim();
        if (newName != null && newName.isNotEmpty && newName != model.model.trim()) {
          proposals.add(_ProposedRename(model, newName));
        }
      }

      if (proposals.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Les modeles sont deja parfaitement organises !')),
        );
        return;
      }

      // Rien n'est ecrit avant que l'utilisateur ait vu et valide la liste :
      // la sortie du modele est une proposition, pas une decision.
      final confirmed = await _showRenameReview(proposals);
      if (!mounted || confirmed != true) return;

      final accepted = proposals.where((p) => p.accepted).toList();
      if (accepted.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aucun renommage selectionne.')),
        );
        return;
      }

      final repo = ref.read(collectionRepositoryProvider);
      final undoSteps = <_AppliedRename>[];

      for (final proposal in accepted) {
        for (final capture in proposal.model.captures.toList()) {
          undoSteps.add(_AppliedRename(
            captureId: capture.id,
            previousBrand: proposal.model.brand,
            previousModel: proposal.model.model,
            previousManuallyVerified: capture.manuallyVerified,
          ));
          await repo.updateCaptureModel(capture.id, brandName, proposal.newName);
        }
      }

      ref.invalidate(brandModelsProvider(brandName));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${undoSteps.length} photo(s) reorganisee(s) — '
            '${accepted.length} modele(s) renomme(s).',
          ),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () => _undoRenames(undoSteps),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de l\'organisation : $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGrouping = false);
    }
  }

  /// Retablit chaque capture dans son modele d'origine, y compris son drapeau
  /// « verifie manuellement ».
  Future<void> _undoRenames(List<_AppliedRename> steps) async {
    final repo = ref.read(collectionRepositoryProvider);
    try {
      for (final step in steps.reversed) {
        await repo.updateCaptureModel(
          step.captureId,
          step.previousBrand,
          step.previousModel,
          markManuallyVerified: step.previousManuallyVerified,
        );
      }
      ref.invalidate(brandModelsProvider(brandName));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Renommages annules.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible d\'annuler : $e')),
      );
    }
  }

  /// Liste les renommages proposes et laisse l'utilisateur decocher ceux qu'il
  /// refuse. Renvoie true si l'utilisateur valide la selection.
  Future<bool?> _showRenameReview(List<_ProposedRename> proposals) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final selected = proposals.where((p) => p.accepted).length;

          return AlertDialog(
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Renommages proposes',
              style: AppFonts.redHat(fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'L\'IA propose ${proposals.length} renommage(s). '
                    'Decochez ceux que vous ne voulez pas appliquer.',
                    style: AppFonts.redHat(fontSize: 13, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
              padding: EdgeInsets.zero,
                      itemCount: proposals.length,
                      itemBuilder: (context, index) {
                        final proposal = proposals[index];
                        return CheckboxListTile(
                          value: proposal.accepted,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (value) => setDialogState(
                            () => proposal.accepted = value ?? false,
                          ),
                          title: Text(
                            proposal.model.model,
                            style: AppFonts.redHat(
                              fontSize: 13,
                              decoration: TextDecoration.lineThrough,
                              color: Colors.grey,
                            ),
                          ),
                          subtitle: Row(
                            children: [
                              const Icon(Icons.arrow_forward_rounded, size: 13),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  proposal.newName,
                                  style: AppFonts.redHat(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: isDark ? Colors.white : Colors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text('Annuler', style: AppFonts.redHat(color: Colors.grey)),
              ),
              TextButton(
                onPressed: selected == 0
                    ? null
                    : () => Navigator.of(dialogContext).pop(true),
                child: Text(
                  'Appliquer ($selected)',
                  style: AppFonts.redHat(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCarsSection(
    BuildContext context,
    AsyncValue<List<CarModel>> modelsAsync,
    bool isDark,
  ) {
    return modelsAsync.when(
      loading: () => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
          child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
        ),
      ),
      error: (err, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
          child: Text('Erreur: $err'),
        ),
      ),
      data: (models) {
        if (models.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.directions_car_filled_outlined,
                    size: 40,
                    color: isDark ? Colors.white24 : Colors.black26,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Aucune voiture',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white30 : Colors.black38,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Tri dynamique des modèles
        final sortedModels = List<CarModel>.from(models);
        switch (_sortOption) {
          case _BrandSortOption.alphabetical:
            sortedModels.sort((a, b) => a.model.toLowerCase().compareTo(b.model.toLowerCase()));
            break;
          case _BrandSortOption.year:
            sortedModels.sort((a, b) {
              final yearA = _extractYear(a.model);
              final yearB = _extractYear(b.model);
              if (yearA != yearB) return yearA.compareTo(yearB);
              return a.model.toLowerCase().compareTo(b.model.toLowerCase());
            });
            break;
          case _BrandSortOption.dateDesc:
            sortedModels.sort((a, b) {
              final dateA = a.captures.isNotEmpty
                  ? a.captures.map((c) => c.date).reduce((max, d) => d.isAfter(max) ? d : max)
                  : DateTime(1900);
              final dateB = b.captures.isNotEmpty
                  ? b.captures.map((c) => c.date).reduce((max, d) => d.isAfter(max) ? d : max)
                  : DateTime(1900);
              return dateB.compareTo(dateA);
            });
            break;
          case _BrandSortOption.defaultSort:
            break;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── En-tête : Titre + Bouton Tri + Bouton IA "Ranger par modèle" ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  Text(
                    'MODÈLES (${models.length})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  const Spacer(),

                  // Bouton Tri (LiquidGlassPill)
                  LiquidGlassPill(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onTap: () => _showSortModalSheet(context, isDark),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.tune_rounded, size: 14, color: isDark ? Colors.white70 : Colors.black87),
                        const SizedBox(width: 5),
                        Text(
                          _sortOptionLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: isDark ? Colors.white54 : Colors.black54),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Bouton Ranger les modèles par IA (Pill iOS Style)
                  InkWell(
                    onTap: _isGrouping ? null : () => _organizeModelsWithAi(models),
                    borderRadius: BorderRadius.circular(100),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _isGrouping
                              ? SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Theme.of(context).colorScheme.onPrimary,
                                  ),
                                )
                              : Icon(Icons.auto_awesome_rounded, color: Theme.of(context).colorScheme.onPrimary, size: 13),
                          const SizedBox(width: 5),
                          Text(
                            'Ranger',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Liste des modèles triés
            for (final model in sortedModels)
              Builder(
                builder: (context) {
                  final captures = model.captures.toList();
                  captures.sort((a, b) => b.date.compareTo(a.date));

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                model.model,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${captures.length} photo${captures.length > 1 ? "s" : ""}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(
                        height: 140,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          // Les 12px de marge de la derniere vignette
                          // completent les 8 d'ici pour retomber sur 20.
                          padding: const EdgeInsets.only(left: 20, right: 8),
                          itemCount: captures.length,
                          itemBuilder: (context, cIndex) {
                            final capture = captures[cIndex];
                            final heroTag = 'brand_detail_hero_${capture.id}';

                            return GestureDetector(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (context) => CollectionDetailScreen(
                                      captures: captures,
                                      initialIndex: cIndex,
                                      heroTagPrefix: 'brand_detail_hero_',
                                    ),
                                  ),
                                ).then((_) {
                                  ref.invalidate(brandModelsProvider(brandName));
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(right: 12.0),
                                child: Hero(
                                  tag: heroTag,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: CarImage(
                                      imagePath: capture.imagePath,
                                      width: 140,
                                      height: 140,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Divider(
                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }

  void _showSortModalSheet(BuildContext context, bool isDark) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1C1C1E).withValues(alpha: 0.92)
                    : Colors.white.withValues(alpha: 0.95),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.08),
                  width: 0.8,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Poignée iOS
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black26,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'TRIER LES MODÈLES',
                    style: AppFonts.redHat(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSortOptionTile(
                    _BrandSortOption.defaultSort,
                    'Default',
                    Icons.auto_awesome_outlined,
                    isDark,
                  ),
                  _buildSortOptionTile(
                    _BrandSortOption.dateDesc,
                    'Date de prise',
                    Icons.calendar_today_rounded,
                    isDark,
                  ),
                  _buildSortOptionTile(
                    _BrandSortOption.alphabetical,
                    'Nom',
                    Icons.sort_by_alpha_rounded,
                    isDark,
                  ),
                  _buildSortOptionTile(
                    _BrandSortOption.year,
                    'Année de sortie',
                    Icons.history_toggle_off_rounded,
                    isDark,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSortOptionTile(
      _BrandSortOption option, String title, IconData icon, bool isDark) {
    final isSelected = _sortOption == option;
    final accent = AppTheme.ink(isDark);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() => _sortOption = option);
            Navigator.of(context).pop();
          },
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isSelected
                  ? accent.withValues(alpha: isDark ? 0.2 : 0.1)
                  : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03)),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? accent.withValues(alpha: 0.5)
                    : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04)),
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected ? accent : (isDark ? Colors.white60 : Colors.black54),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected
                        ? (isDark ? Colors.white : Colors.black87)
                        : (isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
                const Spacer(),
                if (isSelected)
                  Icon(Icons.check_circle_rounded, size: 20, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


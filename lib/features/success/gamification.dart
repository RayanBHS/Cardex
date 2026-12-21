import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/database/brand_achievements_data.dart';
import '../../core/database/car_capture.dart';
import '../../core/services/brand_achievement_service.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/liquid_glass.dart';

/// Points gagnes par source. Les paliers de succes generaux valent plus
/// qu'une photo seule ; les trophees de marque suivent leur rarete.
class Xp {
  Xp._();
  static const perCapture = 10;
  static const perGeneralLevel = 120;

  static int forRarity(AchievementRarity r) => switch (r) {
        AchievementRarity.common => 60,
        AchievementRarity.rare => 120,
        AchievementRarity.epic => 250,
        AchievementRarity.legendary => 500,
      };
}

/// Niveau du joueur, tire de l'ensemble de sa collection.
class PlayerProgress {
  final int xp;
  final int level;
  final int levelStartXp;
  final int nextLevelXp;
  final int streakDays;

  const PlayerProgress._(this.xp, this.level, this.levelStartXp, this.nextLevelXp, this.streakDays);

  /// XP cumulee necessaire pour atteindre [level] (le niveau 1 est a 0).
  static int xpForLevel(int level) => level <= 1 ? 0 : (150 * math.pow(level - 1, 1.6)).round();

  factory PlayerProgress.compute({
    required List<CarCapture> captures,
    required Iterable<int> generalLevels,
    required Iterable<BrandAchievementResult> brandResults,
    DateTime? now,
  }) {
    var xp = captures.length * Xp.perCapture;
    xp += generalLevels.fold(0, (sum, l) => sum + l * Xp.perGeneralLevel);
    for (final r in brandResults) {
      if (r.isUnlocked) xp += Xp.forRarity(r.definition.rarity);
    }

    var level = 1;
    while (xp >= xpForLevel(level + 1)) {
      level++;
    }
    return PlayerProgress._(xp, level, xpForLevel(level), xpForLevel(level + 1), _streak(captures, now ?? DateTime.now()));
  }

  /// Jours consecutifs avec au moins une photo, en finissant aujourd'hui ou
  /// hier (la serie ne casse pas avant la fin de la journee).
  static int _streak(List<CarCapture> captures, DateTime now) {
    final days = captures.map((c) => DateTime(c.date.year, c.date.month, c.date.day)).toSet();
    var day = DateTime(now.year, now.month, now.day);
    if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
    var streak = 0;
    while (days.contains(day)) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  double get levelProgress =>
      nextLevelXp > levelStartXp ? ((xp - levelStartXp) / (nextLevelXp - levelStartXp)).clamp(0.0, 1.0) : 1;

  String get rank {
    if (level >= 20) return 'Légende';
    if (level >= 15) return 'Maître spotter';
    if (level >= 10) return 'Expert';
    if (level >= 6) return 'Chasseur';
    if (level >= 3) return 'Spotter';
    return 'Apprenti spotter';
  }
}

/// Couleur d'un palier (rangs en pastels, du premier au cinquieme).
Color tierColor(int level) => switch (level) {
      <= 0 => Colors.grey,
      1 => AppTheme.mint,
      2 => AppTheme.blue,
      3 => AppTheme.violet,
      4 => AppTheme.pink,
      _ => AppTheme.amber,
    };

/// Anneau de progression dessine (plus fin et plus net que l'indicateur
/// Material, avec un bout arrondi).
class ProgressRing extends StatelessWidget {
  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Widget? child;

  const ProgressRing({
    super.key,
    required this.value,
    required this.size,
    this.stroke = 8,
    required this.color,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: const Cubic(0.16, 1, 0.3, 1),
      builder: (context, v, _) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(v, stroke, color, Theme.of(context).brightness == Brightness.dark),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final double stroke;
  final Color color;
  final bool isDark;

  _RingPainter(this.value, this.stroke, this.color, this.isDark);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.1);
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);
    if (value <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * value, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

/// Carte du joueur : niveau dans l'anneau, rang, barre d'XP, serie.
class PlayerCard extends StatelessWidget {
  final PlayerProgress progress;
  final int unlocked;
  final int total;

  const PlayerCard({super.key, required this.progress, required this.unlocked, required this.total});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = AppTheme.ink(isDark);
    final p = progress;
    final toNext = p.nextLevelXp - p.xp;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF17171A) : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ProgressRing(
                value: p.levelProgress,
                size: 96,
                stroke: 8,
                color: AppTheme.amber,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'NIV.',
                      style: AppFonts.redHat(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1, color: ink.withValues(alpha: 0.5)),
                    ),
                    Text(
                      '${p.level}',
                      style: AppFonts.redHat(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        letterSpacing: -1,
                        color: ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.rank,
                      style: AppFonts.redHat(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${p.xp} XP · encore $toNext pour le niveau ${p.level + 1}',
                      style: AppFonts.redHat(fontSize: 12.5, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.58)),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: p.levelProgress),
                        duration: const Duration(milliseconds: 900),
                        curve: const Cubic(0.16, 1, 0.3, 1),
                        builder: (context, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 6,
                          color: AppTheme.amber,
                          backgroundColor: ink.withValues(alpha: 0.1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Counter(icon: Icons.emoji_events_rounded, tint: AppTheme.amber, value: '$unlocked/$total', label: 'Trophées'),
              const SizedBox(width: 8),
              _Counter(
                icon: Icons.local_fire_department_rounded,
                tint: AppTheme.pink,
                value: '${p.streakDays} j',
                label: 'Série',
              ),
              const SizedBox(width: 8),
              _Counter(
                icon: Icons.pie_chart_rounded,
                tint: AppTheme.blue,
                value: '${total == 0 ? 0 : (unlocked * 100 / total).round()} %',
                label: 'Complété',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String value;
  final String label;

  const _Counter({required this.icon, required this.tint, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink(Theme.of(context).brightness == Brightness.dark);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(color: ink.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            Icon(icon, size: 18, color: tint),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    style: AppFonts.redHat(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(label, style: AppFonts.redHat(fontSize: 11, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.58))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Objectif proche : ce qu'il manque pour le prochain palier.
class GoalCard extends StatelessWidget {
  final String title;
  final String emoji;
  final int current;
  final int target;
  final double percent;
  final int nextLevel;
  final VoidCallback onTap;

  const GoalCard({
    super.key,
    required this.title,
    required this.emoji,
    required this.current,
    required this.target,
    required this.percent,
    required this.nextLevel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink(Theme.of(context).brightness == Brightness.dark);
    final remaining = math.max(0, target - current);
    final color = tierColor(nextLevel);
    return GlassPress(
      onTap: onTap,
      child: Container(
        width: 168,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: ink.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(18)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProgressRing(
              value: percent,
              size: 46,
              stroke: 4,
              color: color,
              child: Icon(AppIcons.forEmoji(emoji), size: 20, color: color),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.redHat(fontSize: 14, fontWeight: FontWeight.w800, color: ink),
            ),
            const SizedBox(height: 2),
            Text(
              remaining <= 1 ? 'Plus qu\'une !' : 'Plus que $remaining',
              style: AppFonts.redHat(fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
            ),
            Text(
              'pour le palier $nextLevel',
              style: AppFonts.redHat(fontSize: 11.5, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.5)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Medaille de la vitrine : icone dans un anneau de la couleur du palier,
/// points des paliers dessous ; grisee tant qu'elle n'est pas gagnee.
class MedalTile extends StatelessWidget {
  final String title;
  final String emoji;
  final int level;
  final int totalLevels;
  final double percent;
  final VoidCallback onTap;

  const MedalTile({
    super.key,
    required this.title,
    required this.emoji,
    required this.level,
    required this.totalLevels,
    required this.percent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink(Theme.of(context).brightness == Brightness.dark);
    final unlocked = level > 0;
    final maxed = level >= totalLevels;
    final color = unlocked ? tierColor(level) : ink.withValues(alpha: 0.3);

    return GlassPress(
      onTap: onTap,
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              ProgressRing(
                value: maxed ? 1 : percent,
                size: 74,
                stroke: 4,
                color: color,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: unlocked ? color.withValues(alpha: 0.18) : ink.withValues(alpha: 0.05),
                  ),
                  child: Icon(AppIcons.forEmoji(emoji), size: 26, color: unlocked ? color : ink.withValues(alpha: 0.3)),
                ),
              ),
              if (!unlocked)
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Theme.of(context).scaffoldBackgroundColor),
                    child: Icon(Icons.lock_rounded, size: 13, color: ink.withValues(alpha: 0.5)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i <= totalLevels; i++)
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= level ? tierColor(i) : ink.withValues(alpha: 0.15),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.redHat(
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: ink.withValues(alpha: unlocked ? 1 : 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

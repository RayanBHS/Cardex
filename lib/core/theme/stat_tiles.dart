import 'package:flutter/material.dart';

import 'app_fonts.dart';
import 'app_theme.dart';

/// Une valeur chiffree : icone pastel ronde, gros chiffre, legende.
class StatTileData {
  final IconData icon;
  final Color tint;
  final String label;
  final String value;

  const StatTileData({
    required this.icon,
    required this.tint,
    required this.label,
    required this.value,
  });
}

/// Tuiles de chiffres sur deux colonnes, de hauteur libre : une valeur sur
/// deux lignes n'est jamais tronquee.
class StatTileGrid extends StatelessWidget {
  final List<StatTileData> tiles;
  final int columns;
  final double gap;

  const StatTileGrid({super.key, required this.tiles, this.columns = 2, this.gap = 10});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final width = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in tiles) SizedBox(width: width, child: StatTile(data: t)),
          ],
        );
      },
    );
  }
}

class StatTile extends StatelessWidget {
  final StatTileData data;
  const StatTile({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? Colors.white : Colors.black;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF17171A) : Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: data.tint.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(data.icon, size: 16, color: AppTheme.tintOn(data.tint, isDark)),
          ),
          const SizedBox(height: 12),
          Text(
            data.value,
            style: AppFonts.redHat(
              color: ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              height: 1.15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            data.label,
            style: AppFonts.redHat(
              color: ink.withValues(alpha: 0.58),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ligne d'information groupee : icone pastel dans un carre, titre, valeur.
class InfoRow extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String title;
  final String value;

  const InfoRow({
    super.key,
    required this.icon,
    required this.tint,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? Colors.white : Colors.black;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppTheme.tintOn(tint, isDark)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppFonts.redHat(
                    color: ink.withValues(alpha: 0.58),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppFonts.redHat(
                    color: ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte translucide qui serre ses lignes (groupe de reglages).
class GroupCard extends StatelessWidget {
  final List<Widget> children;
  const GroupCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? Colors.white : Colors.black;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        // Carte blanche en clair, voile translucide en sombre.
        color: isDark ? ink.withValues(alpha: 0.06) : Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                // Le separateur part du texte, pas du bord.
                padding: const EdgeInsets.only(left: 46),
                child: Container(height: 1, color: ink.withValues(alpha: 0.06)),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Titre de groupe en petites capitales, decale comme les groupes de reglages.
class GroupTitle extends StatelessWidget {
  final String text;
  const GroupTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 14, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: AppFonts.redHat(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.5),
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

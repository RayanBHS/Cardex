import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/theme/liquid_glass.dart';

/// Crédit obligatoire des fonds de carte.
///
/// Les tuiles viennent d'OpenStreetMap, dont les données sont publiées sous
/// licence ODbL : elle impose d'afficher le crédit et de renvoyer vers la page
/// de licence. Cela ne dépend ni du nombre d'utilisateurs ni du volume de
/// trafic, donc la pastille est présente sur toutes les cartes de l'app.
///
/// Volontairement minuscule et translucide, dans le même verre que le reste de
/// l'interface, pour ne pas manger la carte.
class OsmAttribution extends StatefulWidget {
  const OsmAttribution({super.key, this.compact = false, this.collapsible = false});

  /// Version courte, pour les petites cartes encastrées.
  final bool compact;

  /// Affiché au chargement de la carte, puis replié en un « i » qui le
  /// redéploie au toucher : pour les cartes décoratives où le crédit gênerait.
  final bool collapsible;

  @override
  State<OsmAttribution> createState() => _OsmAttributionState();
}

class _OsmAttributionState extends State<OsmAttribution> {
  static final Uri _license = Uri.parse('https://www.openstreetmap.org/copyright');
  static const _shownFor = Duration(seconds: 4);

  bool _expanded = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.collapsible) _timer = Timer(_shownFor, _collapse);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _collapse() {
    if (mounted) setState(() => _expanded = false);
  }

  void _onTap() {
    if (widget.collapsible && !_expanded) {
      setState(() => _expanded = true);
      _timer?.cancel();
      _timer = Timer(_shownFor, _collapse);
      return;
    }
    launchUrl(_license, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? Colors.white70 : Colors.black87;

    return Semantics(
      link: true,
      label: 'Fond de carte OpenStreetMap, voir la licence',
      child: GestureDetector(
        onTap: _onTap,
        child: GlassSurface(
          tone: GlassTone.leger,
          padding: EdgeInsets.symmetric(horizontal: _expanded ? 8 : 4, vertical: _expanded ? 3 : 4),
          shadow: const [],
          child: AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: const Cubic(0.16, 1, 0.3, 1),
            child: _expanded
                ? Text(
                    widget.compact ? '© OpenStreetMap' : '© OpenStreetMap contributors',
                    style: AppFonts.redHat(fontSize: 9.5, fontWeight: FontWeight.w600, color: color),
                  )
                : Icon(Icons.info_outline_rounded, size: 12, color: color),
          ),
        ),
      ),
    );
  }
}

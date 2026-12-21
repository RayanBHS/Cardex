import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../core/database/car_capture.dart';
import '../widgets/car_image.dart';

/// Couches et marqueurs communs a la carte d'accueil et a la carte plein ecran.
/// Cache disque dedie aux tuiles, pour ne pas evincer les logos et photos
/// du cache general. Une tuile vaut quelques ko : 4 000 tuiles, quelques
/// dizaines de Mo au plus, gardees un mois.
final _tileCache = CacheManager(
  Config('cardex_osm_tiles',
      stalePeriod: const Duration(days: 30), maxNrOfCacheObjects: 4000),
);

/// Fournisseur de tuiles qui passe par le cache disque.
class CachedTileProvider extends TileProvider {
  CachedTileProvider({super.headers});

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return CachedNetworkImageProvider(
      getTileUrl(coordinates, options),
      headers: headers,
      cacheManager: _tileCache,
    );
  }
}

class MapLayers {
  MapLayers._();

  static const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  // Inversion des tuiles OSM standard, legerement assombrie, pour un fond
  // de carte noir coherent avec le reste de l'interface.
  static const _darkTiles = ColorFilter.matrix(<double>[
    -0.8,
    0,
    0,
    0,
    230,
    0,
    -0.8,
    0,
    0,
    230,
    0,
    0,
    -0.8,
    0,
    230,
    0,
    0,
    0,
    1,
    0,
  ]);

  /// Fond affiche avant l'arrivee des tuiles : le gris clair par defaut de
  /// flutter_map faisait un flash blanc au chargement.
  static Color background(bool isDark) =>
      isDark ? const Color(0xFF111113) : const Color(0xFFE9E9EE);

  /// Fond de carte OpenStreetMap (gratuit, aucune cle d'API).
  ///
  /// Les tuiles sont gardees sur le telephone : la politique d'usage d'OSM
  /// demande de ne pas les retelecharger a chaque affichage, et un quartier
  /// deja vu s'affiche aussitot, meme hors ligne.
  static Widget tiles(bool isDark) {
    final layer = TileLayer(
      urlTemplate: _tileUrl,
      userAgentPackageName: 'com.antigravity.cardex',
      tileProvider: CachedTileProvider(),
    );
    return isDark
        ? ColorFiltered(colorFilter: _darkTiles, child: layer)
        : layer;
  }
}

/// Point bleu de l'utilisateur : un rond blanc cercle d'un halo.
class UserPositionDot extends StatelessWidget {
  const UserPositionDot({super.key});

  static const double size = 30;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Votre position',
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF7BB8FF).withValues(alpha: 0.22),
        ),
        child: Center(
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF7BB8FF),
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.35),
                    blurRadius: 6,
                    offset: Offset(0, 2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Vignette ronde d'une capture posee sur la carte.
class CaptureMarker extends StatelessWidget {
  final CarCapture capture;
  final bool selected;
  final double size;

  const CaptureMarker({
    super.key,
    required this.capture,
    this.selected = false,
    this.size = 50,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: const Cubic(0.16, 1, 0.3, 1),
      padding: EdgeInsets.all(selected ? 3 : 2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: selected ? 1 : 0.85),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: selected ? 0.5 : 0.35),
            blurRadius: selected ? 14 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child:
            CarImage(imagePath: capture.imagePath, width: size, height: size),
      ),
    );
  }
}

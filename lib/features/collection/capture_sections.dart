// Sections de la fiche d'une photo : lieu de prise de vue et reglages de
// l'appareil. Sorties de collection_detail_screen.dart.
import 'dart:io';

import 'package:exif/exif.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/database/car_capture.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/liquid_glass.dart';
import '../../core/theme/stat_tiles.dart';
import '../map/map_layers.dart';
import '../map/map_screen.dart';
import '../widgets/osm_attribution.dart';

/// Mini-carte figee du lieu de la photo ; un toucher ouvre la grande carte.
class CaptureMapSection extends StatelessWidget {
  final CarCapture capture;
  const CaptureMapSection({super.key, required this.capture});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lat = capture.latitude;
    final lng = capture.longitude;
    if (lat == null || lng == null) return const SizedBox.shrink();

    final point = LatLng(lat, lng);
    final ink = AppTheme.ink(isDark);

    void openMap() => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MapScreen(initialCenter: point, initialZoom: 15),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassPress(
          onTap: openMap,
          scale: 0.98,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 230,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Fond pendant le chargement des tuiles : pas de trou blanc.
                  ColoredBox(color: isDark ? const Color(0xFF17171A) : const Color(0xFFE9E9EE)),
                  // Carte figee : elle ne dispute pas le glissement du volet.
                  IgnorePointer(
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: point,
                        initialZoom: 15,
                        backgroundColor: Colors.transparent,
                        interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                      ),
                      children: [
                        MapLayers.tiles(isDark),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: point,
                              width: 56,
                              height: 56,
                              child: CaptureMarker(capture: capture, selected: true, size: 48),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Positioned(left: 8, bottom: 8, child: OsmAttribution(compact: true)),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: LiquidGlassCircle(
                      icon: Icons.open_in_full_rounded,
                      size: 38,
                      iconSize: 17,
                      tooltip: 'Ouvrir la carte',
                      onTap: openMap,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        GroupCard(
          children: [
            if (capture.locationName != null && capture.locationName!.isNotEmpty)
              InfoRow(icon: Icons.place_rounded, tint: AppTheme.mint, title: 'Lieu', value: capture.locationName!),
            InfoRow(
              icon: Icons.my_location_rounded,
              tint: AppTheme.blue,
              title: 'Coordonnées',
              value: '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Touchez la carte pour l\'agrandir.',
          textAlign: TextAlign.center,
          style: AppFonts.redHat(fontSize: 12, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.45)),
        ),
      ],
    );
  }
}

/// Reglages de l'appareil (EXIF) et taille du fichier, en tuiles.
class CapturePhotoMeta extends StatelessWidget {
  final CarCapture capture;
  final Map<String, IfdTag>? meta;
  final Size? dimensions;
  const CapturePhotoMeta({super.key, required this.capture, this.meta, this.dimensions});

  /// Valeur EXIF « a/b » en nombre (les EXIF stockent des fractions).
  static double? _rational(String raw) {
    final parts = raw.split('/');
    if (parts.length == 2) {
      final n = double.tryParse(parts[0].trim());
      final d = double.tryParse(parts[1].trim());
      if (n != null && d != null && d != 0) return n / d;
    }
    return double.tryParse(raw.trim());
  }

  /// « 57/10000 » devient « 1/175 s », « 2 » reste « 2 s ».
  static String _formatExposure(String raw) {
    final v = _rational(raw);
    if (v == null || v <= 0) return '$raw s';
    if (v >= 1) return '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)} s';
    return '1/${(1 / v).round()} s';
  }

  /// « 219/50 » devient « 4,4 mm ».
  static String _formatFocal(String raw) {
    final v = _rational(raw);
    if (v == null) return '$raw mm';
    return '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1).replaceAll('.', ',')} mm';
  }

  @override
  Widget build(BuildContext context) {
    // Rassemble les paramètres disponibles
    final params = <_PhotoParam>[];

    if (meta != null) {
      final m = meta!;

      // ISO
      final iso = m['EXIF ISOSpeedRatings'] ?? m['Image ISOSpeedRatings'];
      if (iso != null) {
        params.add(_PhotoParam('ISO', iso.printable, Icons.iso_rounded));
      }

      // Vitesse d'obturation
      final exp = m['EXIF ExposureTime'];
      if (exp != null) {
        params.add(_PhotoParam('Exposition', _formatExposure(exp.printable), Icons.shutter_speed_rounded));
      }

      // Focale
      final focal = m['EXIF FocalLength'];
      if (focal != null) {
        params.add(_PhotoParam('Focale', _formatFocal(focal.printable), Icons.center_focus_strong_rounded));
      }

      // Ouverture f/
      final aperture = m['EXIF FNumber'] ?? m['EXIF ApertureValue'];
      if (aperture != null) {
        final raw = aperture.printable;
        // Convertir "28/10" → "f/2.8"
        String display = raw;
        if (raw.contains('/')) {
          final parts = raw.split('/');
          if (parts.length == 2) {
            final n = double.tryParse(parts[0]);
            final d = double.tryParse(parts[1]);
            if (n != null && d != null && d != 0) {
              display = 'f/${(n / d).toStringAsFixed(1)}';
            }
          }
        } else {
          display = 'f/$raw';
        }
        params.add(_PhotoParam('Ouverture', display, Icons.camera_rounded));
      }

    }

    final size = dimensions;
    if (size != null) {
      final width = size.width.round();
      final height = size.height.round();
      final mpx = (width * height / 1000000).toStringAsFixed(1);
      params.add(_PhotoParam('Résolution · $width×$height', '$mpx Mpx',
          Icons.photo_size_select_actual_rounded));
    }

    // Taille du fichier (toujours disponible)
    final file = File(capture.imagePath);
    if (file.existsSync()) {
      final bytes = file.lengthSync();
      final String sizeStr;
      if (bytes >= 1024 * 1024) {
        sizeStr = '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
      } else {
        sizeStr = '${(bytes / 1024).toStringAsFixed(0)} Ko';
      }
      params.add(_PhotoParam('Taille du fichier', sizeStr, Icons.sd_card_rounded));
    }

    if (params.isEmpty) return const SizedBox.shrink();

    const tints = [AppTheme.amber, AppTheme.blue, AppTheme.violet, AppTheme.pink, AppTheme.mint];
    return StatTileGrid(
      tiles: [
        for (var i = 0; i < params.length; i++)
          StatTileData(
            icon: params[i].icon,
            tint: tints[i % tints.length],
            label: params[i].label,
            value: params[i].value,
          ),
      ],
    );
  }
}

/// Paramètre photo EXIF à afficher dans la grille
class _PhotoParam {
  final String label;
  final String value;
  final IconData icon;
  const _PhotoParam(this.label, this.value, this.icon);
}


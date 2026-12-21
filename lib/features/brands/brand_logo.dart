import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/database/bundled_logos.dart';
import '../../core/theme/app_fonts.dart';

/// Logo d'une marque sur sa tuile blanche, ou son initiale.
///
/// Ordre : logo embarque dans l'app (aucun reseau, voir bundled_logos.dart),
/// sinon logo en ligne garde en cache, sinon l'initiale.
class BrandLogo extends StatelessWidget {
  final String logoUrl;
  final String name;
  final double size;
  final double radius;

  const BrandLogo({
    super.key,
    required this.logoUrl,
    required this.name,
    this.size = 44,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final bundled = kBundledLogos[name];
    final letter = Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: AppFonts.redHat(
          color: Colors.black54,
          fontSize: size * 0.4,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.1),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: bundled != null
          ? Image.asset(
              'assets/logos/$bundled.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, __, ___) => letter,
            )
          : logoUrl.isEmpty
              ? letter
              : CachedNetworkImage(
                  imageUrl: logoUrl,
                  fit: BoxFit.contain,
                  fadeInDuration: const Duration(milliseconds: 160),
                  placeholder: (_, __) => const SizedBox.shrink(),
                  errorWidget: (_, __, ___) => letter,
                ),
    );
  }
}

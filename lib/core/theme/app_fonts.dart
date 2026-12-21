import 'package:flutter/material.dart';

/// Red Hat Display, embarquee dans `fonts/` (licence SIL OFL).
///
/// Les graisses statiques (400 a 900) sont tirees de la police variable du
/// systeme « verre noir ». La famille « Ext » couvre les lettres d'Europe
/// centrale (S, Z, L barres…) absentes du jeu latin de base.
class AppFonts {
  AppFonts._();

  static const String family = 'RedHatDisplay';
  static const List<String> fallback = ['RedHatDisplayExt'];

  static TextStyle redHat({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
    List<FontFeature>? fontFeatures,
  }) {
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: fallback,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
      fontFeatures: fontFeatures,
    );
  }
}

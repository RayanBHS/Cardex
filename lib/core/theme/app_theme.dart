import 'package:flutter/material.dart';
import 'app_fonts.dart';

/// Constantes standardisées de rayons de courbure pour l'ensemble du Design System
class AppRadius {
  AppRadius._();

  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double pill = 99.0;
}

/// Systeme « verre noir » : noir pur, blanc decline en opacites, aucune
/// couleur de marque. L'action principale est blanc plein, texte noir.
/// La couleur est reservee aux statuts et aux pastels des icones.
class AppTheme {
  AppTheme._();

  // Statuts
  static const Color danger = Color(0xFFFF453A);
  static const Color dangerText = Color(0xFFFF6B6B);
  static const Color success = Color(0xFF30D158);
  static const Color switchOn = Color(0xFF34C759);
  static const Color warning = Color(0xFFFF9F0A);

  // Pastels : icones de reglages, tuiles de chiffres, rangs. Toujours l'icone
  // de la teinte sur un fond de la meme teinte a 16 %.
  static const Color amber = Color(0xFFFFD166);
  static const Color violet = Color(0xFFC4A3FF);
  static const Color blue = Color(0xFF7BB8FF);
  static const Color pink = Color(0xFFFF9AB0);
  static const Color mint = Color(0xFF6FE3A1);

  // Theme clair (conserve pour qui le choisit dans les reglages)
  static const Color lightBg = Color(0xFFF0F0F0);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightTextPrimary = Color(0xFF000000);
  static const Color lightTextSecondary = Color(0x94000000);

  // Theme sombre
  static const Color darkBg = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF1C1C1E);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0x94FFFFFF); // blanc a 58 %

  /// Pastel lisible sur le fond : tel quel en sombre, assombri en clair (les
  /// pastels purs disparaissent sur un fond presque blanc).
  static Color tintOn(Color tint, bool isDark) {
    if (isDark) return tint;
    final hsl = HSLColor.fromColor(tint);
    return hsl.withLightness((hsl.lightness * 0.62).clamp(0.0, 1.0)).withSaturation((hsl.saturation * 0.9).clamp(0.0, 1.0)).toColor();
  }

  /// Encre de l'interface : blanc sur noir, noir sur clair.
  static Color ink(bool isDark) => isDark ? Colors.white : Colors.black;

  /// Texte pose sur l'encre (le noir d'un bouton blanc plein).
  static Color onInk(bool isDark) => isDark ? Colors.black : Colors.white;

  static ThemeData get lightTheme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final ink = AppTheme.ink(isDark);
    final onInk = AppTheme.onInk(isDark);
    final bg = isDark ? darkBg : lightBg;
    final surface = isDark ? darkSurface : lightSurface;
    final text = isDark ? darkTextPrimary : lightTextPrimary;
    final secondary = isDark ? darkTextSecondary : lightTextSecondary;

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppFonts.family,
      fontFamilyFallback: AppFonts.fallback,
    );

    final pillShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(999));
    final buttonText = AppFonts.redHat(fontSize: 15, fontWeight: FontWeight.w700);

    return base.copyWith(
      primaryColor: ink,
      scaffoldBackgroundColor: bg,
      colorScheme: (isDark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
        primary: ink,
        onPrimary: onInk,
        secondary: ink,
        onSecondary: onInk,
        surface: surface,
        onSurface: text,
        error: danger,
        surfaceTint: Colors.transparent,
      ),
      textTheme: base.textTheme
          .apply(bodyColor: text, displayColor: text)
          .copyWith(
            titleLarge: AppFonts.redHat(
              color: text,
              fontWeight: FontWeight.w800,
              fontSize: 22,
              letterSpacing: -0.5,
            ),
            titleMedium: AppFonts.redHat(
              color: text,
              fontWeight: FontWeight.w700,
              fontSize: 18,
              letterSpacing: -0.3,
            ),
            bodyLarge: AppFonts.redHat(color: text, fontSize: 16, fontWeight: FontWeight.w500),
            bodyMedium: AppFonts.redHat(color: secondary, fontSize: 14, fontWeight: FontWeight.w500),
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: text),
        titleTextStyle: AppFonts.redHat(
          color: text,
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
        ),
      ),
      // Action principale : blanc plein, texte noir, capsule.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: onInk,
          disabledBackgroundColor: ink.withValues(alpha: 0.18),
          disabledForegroundColor: text.withValues(alpha: 0.4),
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(44, 48),
          shape: pillShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: onInk,
          disabledBackgroundColor: ink.withValues(alpha: 0.18),
          minimumSize: const Size(44, 48),
          shape: pillShape,
          textStyle: buttonText,
        ),
      ),
      // Secondaire : surface translucide, texte de l'encre.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          backgroundColor: ink.withValues(alpha: 0.08),
          side: BorderSide.none,
          minimumSize: const Size(44, 48),
          shape: pillShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: text,
          shape: pillShape,
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: text),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: ink,
        foregroundColor: onInk,
        elevation: 0,
        shape: const CircleBorder(),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: ink,
        linearTrackColor: ink.withValues(alpha: 0.24),
        circularTrackColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? switchOn : ink.withValues(alpha: 0.18),
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: ink,
        inactiveTrackColor: ink.withValues(alpha: 0.18),
        thumbColor: Colors.white,
        overlayColor: ink.withValues(alpha: 0.1),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? ink : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(onInk),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: ink,
        selectionColor: ink.withValues(alpha: 0.3),
        selectionHandleColor: ink,
      ),
      // Pas de theme de champ global : chaque champ est pose dans sa propre
      // capsule de verre, un fond ou un anneau par defaut s'y superposerait.
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: AppFonts.redHat(color: text.withValues(alpha: 0.45), fontWeight: FontWeight.w500),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: AppFonts.redHat(
          color: text,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        contentTextStyle: AppFonts.redHat(
          color: text.withValues(alpha: 0.78),
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          height: 1.4,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF1C1C1E) : const Color(0xFF1C1C1E),
        contentTextStyle: AppFonts.redHat(color: Colors.white, fontWeight: FontWeight.w600),
        actionTextColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      dividerTheme: DividerThemeData(color: ink.withValues(alpha: 0.08), thickness: 1),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: AppFonts.redHat(color: text, fontWeight: FontWeight.w600),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        selectedItemColor: ink,
        unselectedItemColor: secondary,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }
}

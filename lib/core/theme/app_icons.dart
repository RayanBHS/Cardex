import 'package:flutter/material.dart';

/// Les succes gardent un emoji dans leurs donnees (il sert d'identifiant
/// visuel stable), mais l'interface n'affiche que des icones : chaque emoji
/// est traduit ici en icone Material arrondie.
class AppIcons {
  AppIcons._();

  static const IconData fallback = Icons.emoji_events_rounded;

  static final Map<String, IconData> _byEmoji = {
    '⚡': Icons.bolt_rounded,
    '👑': Icons.workspace_premium_rounded,
    '🏆': Icons.emoji_events_rounded,
    '💎': Icons.diamond_rounded,
    '🏁': Icons.sports_score_rounded,
    '🌐': Icons.public_rounded,
    '🌍': Icons.public_rounded,
    '🌲': Icons.forest_rounded,
    '🎬': Icons.movie_rounded,
    '🏎': Icons.directions_car_filled_rounded,
    '🚗': Icons.directions_car_filled_rounded,
    '🏛': Icons.account_balance_rounded,
    '🧭': Icons.explore_rounded,
    '🎯': Icons.track_changes_rounded,
    '📼': Icons.videocam_rounded,
    '🚀': Icons.rocket_launch_rounded,
    '🔋': Icons.battery_charging_full_rounded,
    '🔌': Icons.electrical_services_rounded,
    '🎼': Icons.music_note_rounded,
    '🎵': Icons.music_note_rounded,
    '🦅': Icons.flight_rounded,
    '🔱': Icons.change_history_rounded,
    '🐎': Icons.speed_rounded,
    '🦉': Icons.nightlight_round,
    '💤': Icons.bedtime_rounded,
    '🦄': Icons.auto_awesome_rounded,
    '🌟': Icons.star_rounded,
    '🔮': Icons.blur_on_rounded,
    '🔥': Icons.local_fire_department_rounded,
    '🪖': Icons.shield_rounded,
    '🥇': Icons.looks_one_rounded,
    '🥈': Icons.looks_two_rounded,
    '🏅': Icons.military_tech_rounded,
    '🎖': Icons.military_tech_rounded,
    '🎨': Icons.palette_rounded,
    '🖼': Icons.image_rounded,
    '🐂': Icons.pets_rounded,
    '🦬': Icons.pets_rounded,
    '🐺': Icons.pets_rounded,
    '🦁': Icons.pets_rounded,
    '🐆': Icons.pets_rounded,
    '🐍': Icons.gesture_rounded,
    '🦖': Icons.pets_rounded,
    '🌪': Icons.cyclone_rounded,
    '🌀': Icons.cyclone_rounded,
    '🌬': Icons.air_rounded,
    '💨': Icons.air_rounded,
    '⛩': Icons.temple_buddhist_rounded,
    '🗾': Icons.map_rounded,
    '🗺': Icons.map_rounded,
    '🏔': Icons.landscape_rounded,
    '🌅': Icons.wb_twilight_rounded,
    '🌆': Icons.location_city_rounded,
    '🏰': Icons.castle_rounded,
    '🤖': Icons.smart_toy_rounded,
    '🦾': Icons.precision_manufacturing_rounded,
    '💪': Icons.fitness_center_rounded,
    '🥊': Icons.sports_mma_rounded,
    '⚔': Icons.sports_kabaddi_rounded,
    '🌩': Icons.thunderstorm_rounded,
    '🌧': Icons.water_drop_rounded,
    '☁': Icons.cloud_rounded,
    '🌸': Icons.local_florist_rounded,
    '🍀': Icons.eco_rounded,
    '☘': Icons.eco_rounded,
    '🎭': Icons.theater_comedy_rounded,
    '👻': Icons.visibility_off_rounded,
    '🤫': Icons.volume_off_rounded,
    '🕵': Icons.search_rounded,
    '🫅': Icons.workspace_premium_rounded,
    '🎓': Icons.school_rounded,
    '😊': Icons.sentiment_satisfied_rounded,
    '🔄': Icons.autorenew_rounded,
    '🔲': Icons.crop_square_rounded,
    '🚜': Icons.agriculture_rounded,
    '🔴': Icons.circle,
    '📍': Icons.place_rounded,
    '📸': Icons.photo_camera_rounded,
    '🔒': Icons.lock_rounded,
  };

  /// Icone correspondant a un emoji de succes (variantes et drapeaux tolerees).
  static IconData forEmoji(String? emoji) {
    if (emoji == null || emoji.isEmpty) return fallback;
    final base = emoji.replaceAll('️', '').replaceAll('‍', '');
    final direct = _byEmoji[base];
    if (direct != null) return direct;
    // Drapeau (deux indicateurs regionaux) : un pays.
    if (base.runes.isNotEmpty && base.runes.first >= 0x1F1E6 && base.runes.first <= 0x1F1FF) {
      return Icons.flag_rounded;
    }
    final first = String.fromCharCodes([base.runes.first]);
    return _byEmoji[first] ?? fallback;
  }

  static final RegExp _emoji = RegExp(
    '[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}]',
    unicode: true,
  );

  /// Retire les emojis d'un libelle (titres de grade, messages).
  static String stripEmoji(String text) =>
      text.replaceAll(_emoji, '').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
}

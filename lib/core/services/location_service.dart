import 'dart:io' show Platform;

import 'package:geolocator/geolocator.dart';

/// Position d'une capture, quelle que soit son origine.
class CaptureLocation {
  final double latitude;
  final double longitude;
  final String? placeName;

  const CaptureLocation({
    required this.latitude,
    required this.longitude,
    this.placeName,
  });

  CaptureLocation withPlaceName(String? name) => CaptureLocation(
        latitude: latitude,
        longitude: longitude,
        placeName: name ?? placeName,
      );
}

/// Pourquoi la position n'a pas pu être obtenue.
enum LocationFailure {
  /// La localisation est coupée au niveau du système.
  serviceDisabled,

  /// L'utilisateur a refusé l'accès pour cette fois.
  permissionDenied,

  /// Refus définitif : seul un passage par les réglages système le lèvera.
  permissionDeniedForever,

  /// Aucun point obtenu dans le délai imparti.
  timeout,

  /// Erreur inattendue du système de localisation.
  error,
}

/// Résultat d'une demande de position : l'un ou l'autre, jamais les deux.
class LocationResult {
  final CaptureLocation? location;
  final LocationFailure? failure;

  const LocationResult.success(CaptureLocation this.location) : failure = null;
  const LocationResult.failed(LocationFailure this.failure) : location = null;

  bool get isSuccess => location != null;
}

/// Position de l'appareil au moment de la capture.
///
/// La position venait auparavant des seules métadonnées EXIF de l'image. Or le
/// plugin `camera` n'écrit pas de tags GPS : le lieu n'était donc jamais
/// renseigné pour une photo prise dans l'application, seulement pour une photo
/// importée depuis la galerie. La carte et le filtre par lieu restaient vides.
class LocationService {
  LocationService._();

  /// Au-delà, on se rabat sur le dernier point connu : mieux vaut une position
  /// un peu ancienne que pas de position du tout.
  static const _timeLimit = Duration(seconds: 6);

  /// Demande la position courante, en sollicitant la permission si besoin.
  ///
  /// [precise] a faux suffit pour situer un quartier : sur Android la requete
  /// passe alors par le LocationManager du systeme, ce qui evite la fenetre
  /// Google « Precision de la localisation » qu'une requete haute precision
  /// fait surgir a chaque lancement quand ce reglage est coupe.
  static Future<LocationResult> current({bool precise = true}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult.failed(LocationFailure.serviceDisabled);
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationResult.failed(LocationFailure.permissionDeniedForever);
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return const LocationResult.failed(LocationFailure.permissionDenied);
      }

      // Pour situer un quartier, le dernier point connu suffit : il est
      // immediat et ne declenche aucune fenetre systeme.
      if (!precise) {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          return LocationResult.success(
            CaptureLocation(latitude: last.latitude, longitude: last.longitude),
          );
        }
      }

      try {
        final LocationSettings settings;
        if (precise) {
          settings = const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: _timeLimit);
        } else if (Platform.isAndroid) {
          settings = AndroidSettings(
            accuracy: LocationAccuracy.medium,
            forceLocationManager: true,
            timeLimit: _timeLimit,
          );
        } else {
          settings = const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: _timeLimit);
        }
        final position = await Geolocator.getCurrentPosition(locationSettings: settings);
        return LocationResult.success(
          CaptureLocation(latitude: position.latitude, longitude: position.longitude),
        );
      } catch (_) {
        // Delai depasse ou point indisponible : le dernier point connu suffit
        // largement pour situer une voiture croisee dans la rue.
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          return LocationResult.success(
            CaptureLocation(latitude: last.latitude, longitude: last.longitude),
          );
        }
        return const LocationResult.failed(LocationFailure.timeout);
      }
    } catch (_) {
      return const LocationResult.failed(LocationFailure.error);
    }
  }

  /// Message court expliquant pourquoi le lieu n'a pas été enregistré.
  static String describe(LocationFailure failure) {
    switch (failure) {
      case LocationFailure.serviceDisabled:
        return 'Localisation désactivée sur l\'appareil';
      case LocationFailure.permissionDenied:
        return 'Accès à la position refusé';
      case LocationFailure.permissionDeniedForever:
        return 'Accès à la position refusé — à réactiver dans les réglages';
      case LocationFailure.timeout:
        return 'Position introuvable';
      case LocationFailure.error:
        return 'Lieu inconnu';
    }
  }
}

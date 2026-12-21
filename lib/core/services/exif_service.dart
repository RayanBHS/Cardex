import 'dart:convert';
import 'dart:io';
import 'package:exif/exif.dart';
import 'package:http/http.dart' as http;

class ExifGpsResult {
  final double latitude;
  final double longitude;
  final String? locationName;

  const ExifGpsResult({
    required this.latitude,
    required this.longitude,
    this.locationName,
  });
}

class ExifService {
  /// Extrait les coordonnées GPS (Latitude, Longitude) et le lieu (Reverse Geocoding)
  /// à partir des métadonnées EXIF d'un fichier image.
  static Future<ExifGpsResult?> extractGps(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final tags = await readExifFromBytes(bytes);
      if (tags.isEmpty) return null;

      final latTag = tags['GPS GPSLatitude'] ?? tags['GPSLatitude'] ?? tags['Image GPSLatitude'];
      final latRefTag = tags['GPS GPSLatitudeRef'] ?? tags['GPSLatitudeRef'] ?? tags['Image GPSLatitudeRef'];
      final lngTag = tags['GPS GPSLongitude'] ?? tags['GPSLongitude'] ?? tags['Image GPSLongitude'];
      final lngRefTag = tags['GPS GPSLongitudeRef'] ?? tags['GPSLongitudeRef'] ?? tags['Image GPSLongitudeRef'];

      if (latTag != null && lngTag != null) {
        final lat = _parseCoordinate(latTag.values, latRefTag?.printable);
        final lng = _parseCoordinate(lngTag.values, lngRefTag?.printable);

        if (lat != null && lng != null) {
          final locationName = await reverseGeocode(lat, lng);
          return ExifGpsResult(
            latitude: lat,
            longitude: lng,
            locationName: locationName,
          );
        }
      }
    } catch (_) {}
    return null;
  }

  static double? _parseCoordinate(dynamic rawValues, String? ref) {
    try {
      List<dynamic>? list;
      if (rawValues is List) {
        list = rawValues;
      } else if (rawValues is Iterable) {
        list = rawValues.toList();
      } else if (rawValues != null) {
        try {
          list = (rawValues as dynamic).toList() as List<dynamic>?;
        } catch (_) {
          try {
            list = (rawValues as dynamic).values as List<dynamic>?;
          } catch (_) {}
        }
      }

      if (list != null && list.length >= 3) {
        final deg = _ratioToDouble(list[0]);
        final min = _ratioToDouble(list[1]);
        final sec = _ratioToDouble(list[2]);

        if (deg != null && min != null && sec != null) {
          double result = deg + (min / 60.0) + (sec / 3600.0);
          final cleanRef = (ref ?? '').trim().toUpperCase();
          if (cleanRef == 'S' || cleanRef == 'W') {
            result = -result;
          }
          return result;
        }
      }
    } catch (_) {}
    return null;
  }

  static double? _ratioToDouble(dynamic val) {
    if (val == null) return null;
    if (val is Ratio) {
      if (val.denominator == 0) return 0.0;
      return val.numerator / val.denominator;
    } else if (val is num) {
      return val.toDouble();
    } else {
      final str = val.toString().trim();
      if (str.contains('/')) {
        final parts = str.split('/');
        if (parts.length == 2) {
          final n = double.tryParse(parts[0]);
          final d = double.tryParse(parts[1]);
          if (n != null && d != null && d != 0) return n / d;
        }
      }
      return double.tryParse(str);
    }
  }

  /// Convertit des coordonnées (lat, lng) en nom de lieu lisible (ex: Paris, France)
  static Future<String?> reverseGeocode(double lat, double lng) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&zoom=10&addressdetails=1',
      );
      final response = await http.get(
        url,
        headers: {'User-Agent': 'CARDEX-App/1.0'},
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final address = json['address'] as Map<String, dynamic>?;
        if (address != null) {
          final city = address['city'] ??
              address['town'] ??
              address['village'] ??
              address['municipality'] ??
              address['county'];
          final country = address['country'];

          if (city != null && country != null) return '$city, $country';
          if (city != null) return '$city';
          if (country != null) return '$country';
        }
        final displayName = json['display_name'] as String?;
        if (displayName != null) {
          final parts = displayName.split(',');
          return parts.take(2).join(',').trim();
        }
      }
    } catch (_) {}
    return null;
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../services/location_service.dart';

/// Position de l'utilisateur, pour centrer les cartes autour de lui.
///
/// Demandee une fois puis gardee : l'accueil et la carte plein ecran la
/// partagent, et un `ref.invalidate` suffit a la rafraichir. `null` quand la
/// localisation est coupee ou refusee : les cartes se rabattent alors sur les
/// captures.
final userPositionProvider = FutureProvider<LatLng?>((ref) async {
  final result = await LocationService.current(precise: false);
  final loc = result.location;
  return loc == null ? null : LatLng(loc.latitude, loc.longitude);
});

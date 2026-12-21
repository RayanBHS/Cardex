import 'package:cardex/core/services/location_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// Plateforme de localisation simulée : chaque test décrit ce que le système
/// répondrait, et vérifie la décision prise.
class _FakeGeolocator extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  bool serviceEnabled;
  LocationPermission permission;
  LocationPermission permissionAfterRequest;
  Position? currentPosition;
  Object? currentThrows;
  Position? lastKnown;

  int requestCount = 0;

  _FakeGeolocator({
    this.serviceEnabled = true,
    this.permission = LocationPermission.whileInUse,
    LocationPermission? permissionAfterRequest,
    this.currentPosition,
    this.currentThrows,
    this.lastKnown,
  }) : permissionAfterRequest = permissionAfterRequest ?? LocationPermission.whileInUse;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requestCount++;
    return permissionAfterRequest;
  }

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    final boom = currentThrows;
    if (boom != null) throw boom;
    return currentPosition!;
  }

  @override
  Future<Position?> getLastKnownPosition({bool forceLocationManager = false}) async =>
      lastKnown;
}

Position pos(double lat, double lon) => Position(
      latitude: lat,
      longitude: lon,
      timestamp: DateTime(2026),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  group('LocationService.current', () {
    test('renvoie la position quand tout va bien', () async {
      GeolocatorPlatform.instance = _FakeGeolocator(currentPosition: pos(48.8566, 2.3522));

      final result = await LocationService.current();

      expect(result.isSuccess, isTrue);
      expect(result.location!.latitude, closeTo(48.8566, 0.0001));
      expect(result.location!.longitude, closeTo(2.3522, 0.0001));
    });

    test('demande la permission quand elle n a pas encore ete accordee', () async {
      final fake = _FakeGeolocator(
        permission: LocationPermission.denied,
        permissionAfterRequest: LocationPermission.whileInUse,
        currentPosition: pos(1, 2),
      );
      GeolocatorPlatform.instance = fake;

      final result = await LocationService.current();

      expect(fake.requestCount, 1);
      expect(result.isSuccess, isTrue);
    });

    test('ne redemande pas une permission deja accordee', () async {
      final fake = _FakeGeolocator(
        permission: LocationPermission.always,
        currentPosition: pos(1, 2),
      );
      GeolocatorPlatform.instance = fake;

      await LocationService.current();

      expect(fake.requestCount, 0);
    });

    test('signale un refus ponctuel', () async {
      GeolocatorPlatform.instance = _FakeGeolocator(
        permission: LocationPermission.denied,
        permissionAfterRequest: LocationPermission.denied,
      );

      final result = await LocationService.current();

      expect(result.isSuccess, isFalse);
      expect(result.failure, LocationFailure.permissionDenied);
    });

    test('distingue un refus definitif', () async {
      GeolocatorPlatform.instance = _FakeGeolocator(
        permission: LocationPermission.deniedForever,
      );

      final result = await LocationService.current();

      expect(result.failure, LocationFailure.permissionDeniedForever);
      expect(LocationService.describe(result.failure!), contains('réglages'));
    });

    test('signale la localisation coupee au niveau du systeme', () async {
      GeolocatorPlatform.instance = _FakeGeolocator(serviceEnabled: false);

      final result = await LocationService.current();

      expect(result.failure, LocationFailure.serviceDisabled);
    });

    test('se rabat sur le dernier point connu si le releve echoue', () async {
      GeolocatorPlatform.instance = _FakeGeolocator(
        currentThrows: Exception('delai depasse'),
        lastKnown: pos(45.75, 4.85),
      );

      final result = await LocationService.current();

      expect(result.isSuccess, isTrue,
          reason: 'une position un peu ancienne vaut mieux que rien');
      expect(result.location!.latitude, closeTo(45.75, 0.0001));
    });

    test('echoue proprement si meme le dernier point manque', () async {
      GeolocatorPlatform.instance = _FakeGeolocator(
        currentThrows: Exception('delai depasse'),
        lastKnown: null,
      );

      final result = await LocationService.current();

      expect(result.isSuccess, isFalse);
      expect(result.failure, LocationFailure.timeout);
    });

    test('ne laisse pas fuiter une exception du systeme', () async {
      GeolocatorPlatform.instance = _FakeGeolocator(serviceEnabled: true)
        ..permission = LocationPermission.unableToDetermine;

      final result = await LocationService.current();

      expect(result.isSuccess, isFalse);
      expect(result.failure, LocationFailure.permissionDenied);
    });
  });

  group('describe', () {
    test('couvre toutes les causes, sans jargon technique', () {
      for (final failure in LocationFailure.values) {
        final message = LocationService.describe(failure);
        expect(message, isNotEmpty);
        expect(message, isNot(contains('Exception')));
        expect(message, isNot(contains('LocationPermission')));
      }
    });
  });

  group('CaptureLocation', () {
    test('withPlaceName conserve les coordonnees', () {
      const point = CaptureLocation(latitude: 48.85, longitude: 2.35);
      final named = point.withPlaceName('Paris, France');

      expect(named.latitude, point.latitude);
      expect(named.longitude, point.longitude);
      expect(named.placeName, 'Paris, France');
    });

    test('withPlaceName(null) ne perd pas un nom deja connu', () {
      const point =
          CaptureLocation(latitude: 48.85, longitude: 2.35, placeName: 'Paris, France');
      expect(point.withPlaceName(null).placeName, 'Paris, France');
    });
  });
}

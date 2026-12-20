// The phone's position, behind an interface so tests use a fake GPS.

import 'package:geolocator/geolocator.dart';

import 'map_models.dart';

/// Why there is no position.
class LocationUnavailable implements Exception {
  const LocationUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class LocationSource {
  /// The current position. Throws [LocationUnavailable].
  Future<GpsFix> current();
}

class GeolocatorLocationSource implements LocationSource {
  @override
  Future<GpsFix> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationUnavailable('Turn on location to use the map.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const LocationUnavailable(
        'Allow location to add checks to the map.',
      );
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return GpsFix(lat: p.latitude, lng: p.longitude, accuracyM: p.accuracy);
  }
}

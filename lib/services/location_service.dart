import 'package:geolocator/geolocator.dart';

class LocationServiceException implements Exception {
  final String message;
  LocationServiceException(this.message);
  @override
  String toString() => message;
}

class LocationService {
  /// Requests permission (if needed) and returns the current device
  /// position. Throws [LocationServiceException] with a user-friendly
  /// message if location can't be obtained.
  static Future<Position> getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw LocationServiceException(
        'Location services (GPS) are disabled on your device. Please turn on GPS/Location.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw LocationServiceException(
          'Location permission was denied. Please allow location access to submit field proof.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw LocationServiceException(
        'Location permission is permanently denied. Please enable location permissions in App Settings.',
      );
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 15),
    );
  }

  /// Tries to get current location without throwing exceptions (returns null on failure)
  static Future<Position?> tryGetCurrentLocation() async {
    try {
      return await getCurrentLocation();
    } catch (_) {
      return null;
    }
  }

  /// Continuous location stream for live tracking
  static Stream<Position> getPositionStream({
    int distanceFilter = 5,
    int intervalSeconds = 10,
  }) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
        timeLimit: Duration(seconds: intervalSeconds),
      ),
    );
  }
}
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class LocationService {
  /// Under the integration-test harness there is no interactive user to grant
  /// the runtime location permission, and `requestPermission()` blocks on a
  /// native dialog that never resolves — hanging any screen that awaits a city
  /// (e.g. the booking flow stays in BookingLoading forever). Short-circuit to
  /// null so callers fall back to the unfiltered (all-cities) result. Gated on
  /// the same INTEGRATION_TEST dart-define used in main.dart.
  static const _isIntegrationTest =
      bool.fromEnvironment('INTEGRATION_TEST', defaultValue: false);

  static Future<String?> getCity() async {
    if (_isIntegrationTest) return null;
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
      ).timeout(const Duration(seconds: 10));

      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isEmpty) return null;
      final p = placemarks.first;
      final city = p.locality;
      return (city != null && city.isNotEmpty) ? city : p.administrativeArea;
    } catch (_) {
      return null;
    }
  }
}

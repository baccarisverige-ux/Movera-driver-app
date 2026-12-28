import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/logging/driver_log.dart';

/// `POST /locations/reverse-geocode` (contract §10): the address at a point,
/// in the driver's language. For a pickup an offer named only by its
/// coordinates (owner N11, live test 2026-10-26).
class LiveAddressLookup {
  LiveAddressLookup({required ApiClient api}) : _api = api;

  final ApiClient _api;

  static const path = '/api/v1/locations/reverse-geocode';

  /// A bare coordinate pair ("59.195885, 17.597423", "59.2,17.6").
  static final RegExp _coordinates = RegExp(
    r'^-?\d{1,3}(\.\d+)?\s*,\s*-?\d{1,3}(\.\d+)?$',
  );

  /// True when [address] names no place: empty, or only coordinates.
  static bool unnamed(String address) {
    final text = address.trim();
    return text.isEmpty || _coordinates.hasMatch(text);
  }

  /// The address at the point, or null when the server has none (or
  /// could not be asked); the caller keeps what it had.
  Future<String?> reverseGeocode(double latitude, double longitude) async {
    try {
      final found = await _api.post(
        path,
        body: {'latitude': latitude, 'longitude': longitude},
      );
      final address = found['address'];
      return address is String && address.trim().isNotEmpty
          ? address.trim()
          : null;
    } catch (error) {
      DriverLog.warn('reverse geocode failed: $error', name: 'live');
      return null;
    }
  }
}

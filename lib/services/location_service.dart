import 'package:geolocator/geolocator.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  // ── Check & request permission ──────────────────────────────────────────
  Future<bool> checkPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }
    if (permission == LocationPermission.deniedForever) return false;
    return true;
  }

  Future<bool> requestPermission() async {
    final permission = await Geolocator.requestPermission();
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  // ── Get current position ────────────────────────────────────────────────
  Future<Position?> getCurrentPosition() async {
    final hasPermission = await checkPermissions();
    if (!hasPermission) return null;

    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (e) {
      // Fallback to last known position
      return await Geolocator.getLastKnownPosition();
    }
  }

  // ── Format position as Google Maps link ────────────────────────────────
  String formatAsGoogleMapsLink(Position position) {
    return 'https://maps.google.com/?q=${position.latitude},${position.longitude}';
  }

  // ── Format for SMS message ──────────────────────────────────────────────
  String formatLocationMessage(Position position, {String? address}) {
    final lat = position.latitude.toStringAsFixed(6);
    final lng = position.longitude.toStringAsFixed(6);
    final accuracy = position.accuracy.toStringAsFixed(0);
    final mapsLink = formatAsGoogleMapsLink(position);

    return address != null
        ? '$address\nCoords: $lat, $lng (±${accuracy}m)\n$mapsLink'
        : 'Lat: $lat, Lng: $lng (±${accuracy}m)\n$mapsLink';
  }

  // ── Open location in Maps ───────────────────────────────────────────────
  String buildMapsUri(Position position) {
    return 'https://www.google.com/maps/search/?api=1&query='
        '${position.latitude},${position.longitude}';
  }
}

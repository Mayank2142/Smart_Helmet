import 'package:geolocator/geolocator.dart';
import 'permission_service.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  final PermissionService _permissionService = PermissionService();


  Future<bool> requestPermission() async {
    final status = await _permissionService.requestLocation();
    return status.isGranted;
  }

  Future<bool> checkPermissions() async {
    final permission = await _permissionService.requestLocation();
    return permission.isGranted;
  }

  Future<Position?> getCurrentPosition() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return null;

    final granted = await checkPermissions();
    if (!granted) return null;

    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (_) {
      return Geolocator.getLastKnownPosition();
    }
  }

  String formatAsGoogleMapsLink(Position position) {
    return 'https://maps.google.com/?q=${position.latitude},${position.longitude}';
  }
}

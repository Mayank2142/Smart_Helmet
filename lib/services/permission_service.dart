import 'package:permission_handler/permission_handler.dart';

class PermissionSummary {
  final PermissionStatus location;
  final PermissionStatus phone;
  final PermissionStatus sms;

  const PermissionSummary({
    required this.location,
    required this.phone,
    required this.sms,
  });

  bool get allGranted =>
      location.isGranted && phone.isGranted && sms.isGranted;

  bool get anyPermanentlyDenied =>
      location.isPermanentlyDenied ||
      phone.isPermanentlyDenied ||
      sms.isPermanentlyDenied;
}

class PermissionService {
  static final PermissionService _instance = PermissionService._internal();
  factory PermissionService() => _instance;
  PermissionService._internal();

  Future<PermissionSummary> status() async {
    final location = await Permission.locationWhenInUse.status;
    final phone = await Permission.phone.status;
    final sms = await Permission.sms.status;
    return PermissionSummary(location: location, phone: phone, sms: sms);
  }

  Future<PermissionSummary> requestAll() async {
    final statuses = await [
      Permission.locationWhenInUse,
      Permission.phone,
      Permission.sms,
    ].request();

    return PermissionSummary(
      location: statuses[Permission.locationWhenInUse] ?? PermissionStatus.denied,
      phone: statuses[Permission.phone] ?? PermissionStatus.denied,
      sms: statuses[Permission.sms] ?? PermissionStatus.denied,
    );
  }

  Future<PermissionStatus> requestLocation() => Permission.locationWhenInUse.request();
  Future<PermissionStatus> requestPhone() => Permission.phone.request();
  Future<PermissionStatus> requestSms() => Permission.sms.request();

  Future<bool> openSettings() => openAppSettings();
}

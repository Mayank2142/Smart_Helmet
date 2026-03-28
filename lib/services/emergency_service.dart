import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/emergency_contact.dart';
import 'contacts_service.dart';
import 'location_service.dart';
import 'permission_service.dart';

class EmergencyService {
  static final EmergencyService _instance = EmergencyService._internal();
  factory EmergencyService() => _instance;
  EmergencyService._internal();

  final LocationService _locationService = LocationService();
  final ContactsService _contactsService = ContactsService();
  final PermissionService _permissionService = PermissionService();

  Future<EmergencyDispatchResult> dispatchAlert() async {
    final summary = await _permissionService.status();
    if (!summary.sms.isGranted) {
      final requested = await _permissionService.requestSms();
      if (!requested.isGranted) {
        return const EmergencyDispatchResult(
          success: false,
          message: 'SMS permission is required to send crash alerts.',
          position: null,
          sentTo: [],
        );
      }
    }

    final position = await _locationService.getCurrentPosition();
    final contacts = await _contactsService.loadContacts();

    if (contacts.isEmpty) {
      return EmergencyDispatchResult(
        success: false,
        message: 'No emergency contacts configured.',
        position: position,
        sentTo: const [],
      );
    }

    final recipients = contacts.map((e) => e.formattedPhone).join(';');
    final body = Uri.encodeComponent(_buildAlertMessage(position));
    final smsUri = Uri.parse('sms:$recipients?body=$body');

    final launched = await launchUrl(smsUri);

    return EmergencyDispatchResult(
      success: launched,
      message: launched
          ? 'SMS composer opened for ${contacts.length} contact(s).'
          : 'Could not open SMS app.',
      position: position,
      sentTo: launched ? contacts : const [],
    );
  }

  Future<bool> callContact(EmergencyContact contact) async {
    final phoneStatus = await _permissionService.requestPhone();
    if (!phoneStatus.isGranted) return false;
    return launchUrl(Uri.parse('tel:${contact.formattedPhone}'));
  }

  Future<bool> callFirstContact() async {
    final contacts = await _contactsService.loadContacts();
    if (contacts.isEmpty) return false;
    return callContact(contacts.first);
  }

  String _buildAlertMessage(Position? position) {
    if (position == null) {
      return '🚨 Smart Helmet Alert!\nAccident detected.\nLocation unavailable.';
    }

    return '🚨 Smart Helmet Alert!\n'
        'Accident detected.\n'
        'Location: https://maps.google.com/?q=${position.latitude},${position.longitude}';
  }
}

class EmergencyDispatchResult {
  final bool success;
  final String message;
  final Position? position;
  final List<EmergencyContact> sentTo;

  const EmergencyDispatchResult({
    required this.success,
    required this.message,
    required this.position,
    required this.sentTo,
  });
}

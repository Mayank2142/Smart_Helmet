import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/emergency_contact.dart';
import 'location_service.dart';
import 'contacts_service.dart';

class EmergencyService {
  static final EmergencyService _instance = EmergencyService._internal();
  factory EmergencyService() => _instance;
  EmergencyService._internal();

  final LocationService _locationService = LocationService();
  final ContactsService _contactsService = ContactsService();

  // ── Dispatch emergency alert ─────────────────────────────────────────────
  Future<EmergencyDispatchResult> dispatchAlert() async {
    // 1. Fetch GPS location
    final position = await _locationService.getCurrentPosition();

    // 2. Load emergency contacts
    final contacts = await _contactsService.loadContacts();

    if (contacts.isEmpty) {
      return EmergencyDispatchResult(
        success: false,
        message: 'No emergency contacts configured.',
        position: position,
        sentTo: [],
      );
    }

    // 3. Build SMS message
    final smsBody = _buildAlertMessage(position);

    // 4. Send SMS to all contacts
    final sentTo = <EmergencyContact>[];
    for (final contact in contacts) {
      final sent = await _sendSms(contact.formattedPhone, smsBody);
      if (sent) sentTo.add(contact);
    }

    return EmergencyDispatchResult(
      success: sentTo.isNotEmpty,
      message: sentTo.isNotEmpty
          ? 'Alert sent to ${sentTo.length} contact(s).'
          : 'Failed to send alerts.',
      position: position,
      sentTo: sentTo,
    );
  }

  // ── Build SMS message ─────────────────────────────────────────────────────
  String _buildAlertMessage(Position? position) {
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    if (position != null) {
      final mapsLink =
          _locationService.formatAsGoogleMapsLink(position);
      final accuracy = position.accuracy.toStringAsFixed(0);
      return '🚨 CRASH ALERT!\n'
          'Smart Helmet detected a crash at $timeStr.\n\n'
          '📍 Location:\n'
          '${position.latitude.toStringAsFixed(5)}, '
          '${position.longitude.toStringAsFixed(5)}\n'
          '(Accuracy: ±${accuracy}m)\n\n'
          '🗺️ Track location:\n$mapsLink\n\n'
          'Please contact emergency services immediately.';
    } else {
      return '🚨 CRASH ALERT!\n'
          'Smart Helmet detected a crash at $timeStr.\n\n'
          '⚠️ GPS location unavailable.\n'
          'Please contact emergency services immediately.';
    }
  }

  // ── Send SMS via native SMS app ──────────────────────────────────────────
  Future<bool> _sendSms(String phone, String body) async {
    final encoded = Uri.encodeComponent(body);
    final uri = Uri.parse('sms:$phone?body=$encoded');
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  // ── Make emergency call ──────────────────────────────────────────────────
  Future<bool> callContact(EmergencyContact contact) async {
    final uri = Uri.parse('tel:${contact.formattedPhone}');
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  // ── Call 112/911 ─────────────────────────────────────────────────────────
  Future<bool> callEmergencyServices() async {
    const emergencyNumber = '112'; // Universal emergency number
    final uri = Uri.parse('tel:$emergencyNumber');
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  // ── Open location in Maps ─────────────────────────────────────────────────
  Future<bool> openLocationInMaps(Position position) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query='
      '${position.latitude},${position.longitude}',
    );
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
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

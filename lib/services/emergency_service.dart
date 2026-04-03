import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/emergency_contact.dart';
import 'location_service.dart';
import 'contacts_service.dart';

class EmergencyService {
  static final EmergencyService _instance = EmergencyService._internal();
  factory EmergencyService() => _instance;
  EmergencyService._internal();

  final LocationService _locationService = LocationService();
  final ContactsService _contactsService = ContactsService();

  // Platform channel to native Android SmsManager
  static const _smsChannel = MethodChannel('com.smarthelmet/sms');

  // ── Request SMS permission at app startup ─────────────────────────────────
  Future<bool> requestSmsPermission() async {
    try {
      final smsStatus = await Permission.sms.request();
      final phoneStatus = await Permission.phone.request();

      debugPrint('[SmartHelmet] SMS permission: $smsStatus');
      debugPrint('[SmartHelmet] Phone permission: $phoneStatus');

      return smsStatus.isGranted;
    } catch (e) {
      debugPrint('[SmartHelmet] Permission error: $e');
      return false;
    }
  }

  // ── Check if SMS permission is granted ────────────────────────────────────
  Future<bool> hasSmsPermission() async {
    return await Permission.sms.isGranted;
  }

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

    // 3. Check SMS permission
    final hasPermission = await hasSmsPermission();
    if (!hasPermission) {
      debugPrint('[SmartHelmet] SMS permission NOT granted, requesting...');
      final granted = await requestSmsPermission();
      if (!granted) {
        return EmergencyDispatchResult(
          success: false,
          message: 'SMS permission denied. Grant it in Settings.',
          position: position,
          sentTo: [],
        );
      }
    }

    // 4. Build SMS message
    final smsBody = _buildAlertMessage(position);

    // 5. Send SMS directly via native Android SmsManager
    final sentTo = <EmergencyContact>[];
    for (final contact in contacts) {
      final sent = await _sendSmsNative(contact.formattedPhone, smsBody);
      if (sent) sentTo.add(contact);
    }

    return EmergencyDispatchResult(
      success: sentTo.isNotEmpty,
      message: sentTo.isNotEmpty
          ? 'Alert sent to ${sentTo.length} contact(s).'
          : 'Failed to send alerts. Grant SMS permission in Settings.',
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
      final mapsLink = _locationService.formatAsGoogleMapsLink(position);
      final accuracy = position.accuracy.toStringAsFixed(0);
      return 'CRASH ALERT!\n'
          'Smart Helmet detected a crash at $timeStr.\n\n'
          'Location:\n'
          '${position.latitude.toStringAsFixed(5)}, '
          '${position.longitude.toStringAsFixed(5)}\n'
          '(Accuracy: ${accuracy}m)\n\n'
          'Track location:\n$mapsLink\n\n'
          'Please contact emergency services immediately.';
    } else {
      return 'CRASH ALERT!\n'
          'Smart Helmet detected a crash at $timeStr.\n\n'
          'GPS location unavailable.\n'
          'Please contact emergency services immediately.';
    }
  }

  // ── Send SMS via native Android SmsManager (no UI, no picker) ─────────────
  Future<bool> _sendSmsNative(String phone, String body) async {
    try {
      debugPrint('[SmartHelmet] Sending SMS to $phone via native SmsManager...');

      final result = await _smsChannel.invokeMethod('sendSms', {
        'phone': phone,
        'message': body,
      });

      debugPrint('[SmartHelmet] SMS sent successfully to $phone');
      return result == true;
    } catch (e) {
      debugPrint('[SmartHelmet] SMS FAILED to $phone: $e');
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
    const emergencyNumber = '112';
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

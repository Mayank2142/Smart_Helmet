import 'dart:ui';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static FlutterLocalNotificationsPlugin? _plugin;

  static Future<void> initialize(
      FlutterLocalNotificationsPlugin plugin) async {
    _plugin = plugin;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await plugin.initialize(initSettings);

    // Request permission on Android 13+
    await plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static Future<void> showCrashAlert() async {
    if (_plugin == null) return;

    const androidDetails = AndroidNotificationDetails(
      'crash_alerts',
      'Crash Alerts',
      channelDescription: 'Critical crash detection alerts',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'Crash Detected',
      color: Color(0xFFFF1744),
      enableVibration: true,
      playSound: true,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
    );

    const details = NotificationDetails(android: androidDetails);

    await _plugin!.show(
      1,
      '🚨 CRASH DETECTED',
      'Smart Helmet has detected a crash. Tap to view details.',
      details,
    );
  }

  static Future<void> showImpactWarning() async {
    if (_plugin == null) return;

    const androidDetails = AndroidNotificationDetails(
      'impact_warnings',
      'Impact Warnings',
      channelDescription: 'Impact detection warnings',
      importance: Importance.high,
      priority: Priority.high,
    );

    const details = NotificationDetails(android: androidDetails);

    await _plugin!.show(
      2,
      '⚡ Impact Detected',
      'A potential impact was detected. Monitoring for crash confirmation.',
      details,
    );
  }

  static Future<void> cancelAll() async {
    await _plugin?.cancelAll();
  }
}


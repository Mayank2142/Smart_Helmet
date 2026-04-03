import 'package:firebase_database/firebase_database.dart';
import '../models/helmet_data.dart';

class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  // ── Database reference path (matches ESP32 Firebase write path) ─────────
  static const String _helmetDataPath = 'smart_helmet/data';
  static const String _esp32OnlinePath = 'smart_helmet/data/esp32_online';
  static const String _configPath = 'smart_helmet/config';

  DatabaseReference get _helmetRef =>
      _database.ref(_helmetDataPath);
  DatabaseReference get _configRef =>
      _database.ref(_configPath);

  // ── Real-time stream of helmet data ─────────────────────────────────────
  Stream<HelmetData> get helmetDataStream {
    return _helmetRef.onValue.map((event) {
      final snapshot = event.snapshot;
      if (!snapshot.exists || snapshot.value == null) {
        return HelmetData.empty();
      }
      try {
        if (snapshot.value is! Map) return HelmetData.empty();
        final data = Map<dynamic, dynamic>.from(snapshot.value as Map);
        return HelmetData.fromMap(data);
      } catch (e) {
        print('Error parsing real-time DB stream: $e');
        return HelmetData.empty();
      }
    });
  }

  // ── One-time fetch ──────────────────────────────────────────────────────
  Future<HelmetData> fetchHelmetData() async {
    try {
      final snapshot = await _helmetRef.get();
      if (!snapshot.exists || snapshot.value == null) {
        return HelmetData.empty();
      }
      if (snapshot.value is! Map) return HelmetData.empty();
      final data = Map<dynamic, dynamic>.from(snapshot.value as Map);
      return HelmetData.fromMap(data);
    } catch (e) {
      print('Error parsing fetch DB: $e');
      return HelmetData.empty();
    }
  }

  // ── Reset crash flag in Firebase (after alert handled) ─────────────────
  Future<void> resetCrashFlag() async {
    try {
      await _helmetRef.update({
        'crash_detected': false,
        'system_state': 'monitoring',
      });
    } catch (_) {}
  }

  // ── Write acknowledgement to Firebase ──────────────────────────────────
  Future<void> acknowledgeAlert({required bool cancelled}) async {
    try {
      await _helmetRef.update({
        'alert_acknowledged': true,
        'alert_cancelled': cancelled,
        'crash_detected': false,
        'system_state': 'monitoring',
      });
    } catch (_) {}
  }

  // ── Update Alert Countdown settings to Firebase (ESP32 sync) ───────────
  Future<void> updateAlertCountdown(int seconds) async {
    try {
      await _configRef.update({
        'alert_timeout': seconds,
      });
    } catch (_) {}
  }

  // ── Monitor ESP32 connection via .info/connected ────────────────────────
  Stream<bool> get esp32ConnectionStream {
    return _database.ref(_esp32OnlinePath).onValue.map((event) {
      return event.snapshot.value as bool? ?? false;
    });
  }

  // ── Disconnect handler ──────────────────────────────────────────────────
  void enableOfflineCapabilities() {
    _database.goOnline();
    _database.setPersistenceEnabled(true);
  }
}

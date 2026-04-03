import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import '../services/location_service.dart';
import '../services/firebase_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final LocationService _locationService = LocationService();

  bool _locationPermissionGranted = false;
  bool _notificationsEnabled = true;
  int _alertCountdown = 30;
  bool _autoCallEnabled = false;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _loadSettings();
  }

  Future<void> _checkPermissions() async {
    final permission = await Geolocator.checkPermission();
    if (mounted) {
      setState(() {
        _locationPermissionGranted =
            permission == LocationPermission.always ||
                permission == LocationPermission.whileInUse;
      });
    }
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _notificationsEnabled =
            prefs.getBool('notifications_enabled') ?? true;
        _alertCountdown = prefs.getInt('alert_countdown') ?? 30;
        _autoCallEnabled = prefs.getBool('auto_call_enabled') ?? false;
      });
    }
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
      if (key == 'alert_countdown') {
        await FirebaseService().updateAlertCountdown(value);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Permissions
          _SectionHeader(label: 'Permissions'),
          _PermissionTile(
            title: 'Location Access',
            subtitle: _locationPermissionGranted
                ? 'Granted — GPS available for crash alerts'
                : 'Not granted — Required for crash location',
            icon: Icons.location_on_outlined,
            granted: _locationPermissionGranted,
            onTap: () async {
              final granted =
                  await _locationService.requestPermission();
              if (mounted) {
                setState(() =>
                    _locationPermissionGranted = granted);
                if (!granted) {
                  Geolocator.openAppSettings();
                }
              }
            },
          ),

          const SizedBox(height: 8),

          // Alert settings
          _SectionHeader(label: 'Alert Settings'),

          _SettingTile(
            title: 'Push Notifications',
            subtitle: 'Show notifications for crash and impact events',
            icon: Icons.notifications_outlined,
            trailing: Switch(
              value: _notificationsEnabled,
              onChanged: (v) {
                setState(() => _notificationsEnabled = v);
                _saveSetting('notifications_enabled', v);
              },
              activeColor: AppTheme.primaryCyan,
            ),
          ),

          _SettingTile(
            title: 'Alert Countdown',
            subtitle: 'Time before automatic alert dispatch: $_alertCountdown seconds',
            icon: Icons.timer_outlined,
            trailing: DropdownButton<int>(
              value: _alertCountdown,
              dropdownColor: AppTheme.surfaceCard,
              underline: const SizedBox(),
              style: GoogleFonts.spaceGrotesk(
                color: AppTheme.primaryCyan,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
              items: [10, 20, 30, 45, 60].map((s) {
                return DropdownMenuItem(
                    value: s, child: Text('${s}s'));
              }).toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() => _alertCountdown = v);
                _saveSetting('alert_countdown', v);
              },
            ),
          ),

          const SizedBox(height: 8),

          // Firebase
          _SectionHeader(label: 'Firebase Configuration'),
          _InfoTile(
            title: 'Realtime Database',
            subtitle: 'Path: smart_helmet/data',
            icon: Icons.cloud_outlined,
            color: AppTheme.primaryCyan,
          ),
          _InfoTile(
            title: 'ESP32 Status Key',
            subtitle: 'esp32_online (boolean)',
            icon: Icons.developer_board,
            color: AppTheme.accentGreen,
          ),
          _InfoTile(
            title: 'Crash Key',
            subtitle: 'crash_detected (boolean)',
            icon: Icons.warning_amber_outlined,
            color: AppTheme.dangerRed,
          ),

          const SizedBox(height: 8),

          // About
          _SectionHeader(label: 'About'),
          _InfoTile(
            title: 'Smart Helmet System',
            subtitle: 'v1.0.0 · ESP32 + Firebase + Flutter',
            icon: Icons.sports_motorsports,
            color: AppTheme.textSecondary,
          ),
          _InfoTile(
            title: 'Hardware',
            subtitle: 'ESP32 · MPU6050 · IR Sensor · Buzzer · LEDs',
            icon: Icons.memory,
            color: AppTheme.textSecondary,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 0, 8),
      child: Text(
        label.toUpperCase(),
        style: GoogleFonts.spaceGrotesk(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppTheme.textMuted,
          letterSpacing: 1.5,
        ),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.dividerColor),
      ),
      child: ListTile(
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppTheme.surfaceLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppTheme.textSecondary, size: 18),
        ),
        title: Text(
          title,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 12,
            color: AppTheme.textSecondary,
            height: 1.4,
          ),
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool granted;
  final VoidCallback onTap;

  const _PermissionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.granted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        granted ? AppTheme.accentGreen : AppTheme.accentAmber;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: ListTile(
        onTap: granted ? null : onTap,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        title: Text(
          title,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 12,
            color: AppTheme.textSecondary,
            height: 1.4,
          ),
        ),
        trailing: granted
            ? Icon(Icons.check_circle_outline,
                color: AppTheme.accentGreen)
            : TextButton(
                onPressed: onTap,
                child: Text(
                  'Grant',
                  style: GoogleFonts.spaceGrotesk(
                    color: AppTheme.accentAmber,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _InfoTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.dividerColor),
      ),
      child: ListTile(
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppTheme.surfaceLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        title: Text(
          title,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/helmet_data.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/sensor_card.dart';
import '../widgets/status_indicator.dart';
import 'crash_alert_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  bool _alertOpen = false;

  void _maybeShowCrash(HelmetData data) {
    if (!data.crashDetected || _alertOpen || !mounted) return;
    _alertOpen = true;
    Navigator.of(context)
        .push(MaterialPageRoute(
          builder: (_) => CrashAlertScreen(
            onAlertDismissed: () {
              _firebaseService.acknowledgeAlert(cancelled: true);
            },
            onAlertSent: () {
              _firebaseService.acknowledgeAlert(cancelled: false);
            },
          ),
          fullscreenDialog: true,
        ))
        .then((_) => _alertOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      appBar: AppBar(
        title: Text('Smart Helmet Dashboard',
            style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700)),
      ),
      body: StreamBuilder<HelmetData>(
        stream: _firebaseService.helmetDataStream,
        builder: (context, snapshot) {
          final data = snapshot.data ?? HelmetData.empty();
          WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowCrash(data));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StatusIndicator(active: data.systemState == SystemState.monitoring, activeLabel: 'System: ${data.systemState.displayName}', inactiveLabel: 'System: ${data.systemState.displayName}', icon: Icons.radar),
              const SizedBox(height: 10),
              StatusIndicator(active: data.helmetWorn, activeLabel: 'Helmet Worn', inactiveLabel: 'Helmet Not Worn', icon: Icons.verified_user_outlined),
              const SizedBox(height: 10),
              StatusIndicator(active: data.esp32Online, activeLabel: 'ESP32 Online', inactiveLabel: 'ESP32 Offline', icon: Icons.memory),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: SensorCard(label: 'Acceleration X', value: data.ax, unit: 'm/s²', icon: Icons.swap_horiz, color: AppTheme.primaryCyan)),
                  const SizedBox(width: 10),
                  Expanded(child: SensorCard(label: 'Acceleration Y', value: data.ay, unit: 'm/s²', icon: Icons.swap_vert, color: AppTheme.accentGreen)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: SensorCard(label: 'Acceleration Z', value: data.az, unit: 'm/s²', icon: Icons.open_in_full, color: AppTheme.accentAmber)),
                  const SizedBox(width: 10),
                  Expanded(child: SensorCard(label: 'Impact Force', value: data.impactForce, unit: 'N', icon: Icons.warning_amber_rounded, color: AppTheme.dangerRed)),
                ],
              ),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          );
        },
      ),
    );
  }
}

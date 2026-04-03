import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../models/helmet_data.dart';
import '../services/firebase_service.dart';
import '../services/notification_service.dart';
import '../widgets/sensor_card.dart';
import '../widgets/status_indicator.dart';
import '../widgets/acceleration_chart.dart';
import 'crash_alert_screen.dart';
import 'emergency_contacts_screen.dart';
import 'settings_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  final FirebaseService _firebaseService = FirebaseService();

  StreamSubscription<HelmetData>? _dataSubscription;
  HelmetData _currentData = HelmetData.empty();
  bool _crashAlertShown = false;
  Timer? _offlineTimer;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  // History for acceleration chart
  final List<AccelDataPoint> _accelHistory = [];
  static const int _maxHistory = 40;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _subscribeToData();
  }

  void _initAnimations() {
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  void _subscribeToData() {
    _dataSubscription =
        _firebaseService.helmetDataStream.listen((data) {
      if (!mounted) return;

      _offlineTimer?.cancel();
      _offlineTimer = Timer(const Duration(seconds: 15), () {
        if (mounted) {
          setState(() {
            _currentData = _currentData.copyWith(esp32Online: false);
          });
        }
      });

      // Detect crash state change
      if (data.crashDetected && !_crashAlertShown) {
        _crashAlertShown = true;
        NotificationService.showCrashAlert();
        _showCrashAlert();
      } else if (!data.crashDetected) {
        _crashAlertShown = false;
      }

      // Detect impact to show notification
      if (data.systemState == SystemState.impactDetected &&
          _currentData.systemState != SystemState.impactDetected) {
        NotificationService.showImpactWarning();
      }

      // Update history
      _accelHistory.add(AccelDataPoint(
        timestamp: DateTime.now(),
        ax: data.ax,
        ay: data.ay,
        az: data.az,
      ));
      if (_accelHistory.length > _maxHistory) {
        _accelHistory.removeAt(0);
      }

      setState(() {
        _currentData = data;
      });
    });
  }

  void _showCrashAlert() {
    if (!mounted) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => CrashAlertScreen(
          onAlertDismissed: () {
            _firebaseService.acknowledgeAlert(cancelled: true);
            setState(() => _crashAlertShown = false);
          },
          onAlertSent: () {
            _firebaseService.acknowledgeAlert(cancelled: false);
            setState(() => _crashAlertShown = false);
          },
        ),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  void dispose() {
    _offlineTimer?.cancel();
    _dataSubscription?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      appBar: _buildAppBar(),
      body: RefreshIndicator(
        color: AppTheme.primaryCyan,
        backgroundColor: AppTheme.surfaceCard,
        onRefresh: () async {
          final data = await _firebaseService.fetchHelmetData();
          if (mounted) setState(() => _currentData = data);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildTopStatusBar()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildSystemStateCard(),
                  const SizedBox(height: 12),
                  _buildAccelerationSection(),
                  const SizedBox(height: 12),
                  _buildImpactCard(),
                  const SizedBox(height: 12),
                  if (_accelHistory.isNotEmpty) ...[
                    AccelerationChart(history: _accelHistory),
                    const SizedBox(height: 12),
                  ],
                  _buildQuickActions(),
                  const SizedBox(height: 32),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppTheme.darkBackground,
      title: Row(
        children: [
          const Icon(Icons.sports_motorsports,
              color: AppTheme.primaryCyan, size: 22),
          const SizedBox(width: 8),
          Text(
            'Smart Helmet',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
      actions: [
        // Live indicator
        AnimatedBuilder(
          animation: _pulseAnim,
          builder: (_, __) => Container(
            margin: const EdgeInsets.symmetric(vertical: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _currentData.esp32Online
                  ? AppTheme.accentGreen.withOpacity(0.15 * _pulseAnim.value)
                  : AppTheme.dangerRed.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _currentData.esp32Online
                    ? AppTheme.accentGreen.withOpacity(0.4)
                    : AppTheme.dangerRed.withOpacity(0.4),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _currentData.esp32Online
                        ? AppTheme.accentGreen
                        : AppTheme.dangerRed,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  _currentData.esp32Online ? 'LIVE' : 'OFFLINE',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: _currentData.esp32Online
                        ? AppTheme.accentGreen
                        : AppTheme.dangerRed,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: AppTheme.textSecondary),
          color: AppTheme.surfaceCard,
          itemBuilder: (_) => [
            _menuItem('contacts', Icons.contact_phone_outlined,
                'Emergency Contacts'),
            _menuItem('settings', Icons.settings_outlined, 'Settings'),
          ],
          onSelected: (value) {
            if (value == 'contacts') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const EmergencyContactsScreen(),
              ));
            } else if (value == 'settings') {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const SettingsScreen(),
              ));
            }
          },
        ),
      ],
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.textSecondary),
          const SizedBox(width: 10),
          Text(label,
              style: GoogleFonts.spaceGrotesk(
                  color: AppTheme.textPrimary, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildTopStatusBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppTheme.cardGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.dividerColor),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        children: [
          _StatusPill(
            label: 'ESP32',
            value: _currentData.esp32Online ? 'Online' : 'Offline',
            color: _currentData.esp32Online
                ? AppTheme.accentGreen
                : AppTheme.dangerRed,
            icon: Icons.developer_board,
          ),
          const SizedBox(width: 10),
          _StatusPill(
            label: 'Helmet',
            value: _currentData.helmetWorn ? 'Worn' : 'Not Worn',
            color: _currentData.helmetWorn
                ? AppTheme.accentGreen
                : AppTheme.accentAmber,
            icon: Icons.sports_motorsports_outlined,
          ),
          const SizedBox(width: 10),
          _StatusPill(
            label: 'State',
            value: _currentData.systemState.displayName,
            color: _stateColor(_currentData.systemState),
            icon: Icons.radar,
          ),
        ],
      ),
    );
  }

  Color _stateColor(SystemState state) {
    switch (state) {
      case SystemState.monitoring:
        return AppTheme.primaryCyan;
      case SystemState.impactDetected:
        return AppTheme.accentAmber;
      case SystemState.crashConfirmed:
        return AppTheme.dangerRed;
    }
  }

  Widget _buildSystemStateCard() {
    final state = _currentData.systemState;
    final color = _stateColor(state);
    final isCrash = state == SystemState.crashConfirmed;

    return AnimatedBuilder(
      animation: _pulseAnim,
      builder: (_, __) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: isCrash
              ? AppTheme.dangerGradient
              : state == SystemState.impactDetected
                  ? LinearGradient(colors: [
                      AppTheme.warningOrange.withOpacity(0.2),
                      AppTheme.surfaceCard,
                    ])
                  : AppTheme.cardGradient,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCrash
                ? AppTheme.dangerRed
                : color.withOpacity(0.3),
            width: isCrash ? 2 : 1,
          ),
          boxShadow: isCrash
              ? AppTheme.dangerGlow
              : AppTheme.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(0.15),
                border: Border.all(color: color.withOpacity(0.4)),
              ),
              child: Center(
                child: Text(
                  state.emoji,
                  style: const TextStyle(fontSize: 24),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'System State',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 11,
                      color: isCrash
                          ? Colors.white70
                          : AppTheme.textSecondary,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    state.displayName.toUpperCase(),
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isCrash ? Colors.white : color,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            if (isCrash)
              TextButton.icon(
                onPressed: _showCrashAlert,
                icon: const Icon(Icons.warning_amber_rounded, size: 16),
                label: const Text('VIEW'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withOpacity(0.2),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccelerationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'ACCELERATION  (m/s²)',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: SensorCard(
                label: 'X-Axis',
                value: _currentData.ax,
                unit: 'm/s²',
                color: AppTheme.primaryCyan,
                icon: Icons.swap_horiz,
                minValue: -20,
                maxValue: 20,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SensorCard(
                label: 'Y-Axis',
                value: _currentData.ay,
                unit: 'm/s²',
                color: const Color(0xFF7C3AED),
                icon: Icons.swap_vert,
                minValue: -20,
                maxValue: 20,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SensorCard(
                label: 'Z-Axis',
                value: _currentData.az,
                unit: 'm/s²',
                color: AppTheme.accentGreen,
                icon: Icons.height,
                minValue: -20,
                maxValue: 20,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildImpactCard() {
    final impact = _currentData.impactForce;
    final level = impact < 5
        ? 'Normal'
        : impact < 15
            ? 'Elevated'
            : impact < 30
                ? 'High'
                : 'Critical';
    final color = impact < 5
        ? AppTheme.accentGreen
        : impact < 15
            ? AppTheme.accentAmber
            : impact < 30
                ? AppTheme.warningOrange
                : AppTheme.dangerRed;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppTheme.cardGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt, color: color, size: 18),
              const SizedBox(width: 6),
              Text(
                'IMPACT FORCE',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                  letterSpacing: 1.5,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withOpacity(0.4)),
                ),
                child: Text(
                  level,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                impact.toStringAsFixed(1),
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: color,
                  height: 1,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'G',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (impact / 40).clamp(0.0, 1.0),
              backgroundColor: AppTheme.surfaceLight,
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          child: _ActionButton(
            icon: Icons.contact_phone_outlined,
            label: 'Emergency\nContacts',
            color: AppTheme.primaryCyan,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const EmergencyContactsScreen()),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ActionButton(
            icon: Icons.warning_amber_rounded,
            label: 'Test\nAlert',
            color: AppTheme.accentAmber,
            onTap: () {
              // Manually trigger crash alert screen for testing
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => CrashAlertScreen(
                  isTestMode: true,
                  onAlertDismissed: () {},
                  onAlertSent: () {},
                ),
              ));
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ActionButton(
            icon: Icons.settings_outlined,
            label: 'Settings',
            color: AppTheme.textSecondary,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Sub-widgets ─────────────────────────────────────────────────────────────

class _StatusPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _StatusPill({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 12, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 9,
                    color: AppTheme.textMuted,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

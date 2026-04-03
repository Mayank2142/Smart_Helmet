import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../models/emergency_contact.dart';
import '../services/emergency_service.dart';
import '../services/contacts_service.dart';
import '../services/location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CrashAlertScreen extends StatefulWidget {
  final VoidCallback onAlertDismissed;
  final VoidCallback onAlertSent;
  final bool isTestMode;

  const CrashAlertScreen({
    super.key,
    required this.onAlertDismissed,
    required this.onAlertSent,
    this.isTestMode = false,
  });

  @override
  State<CrashAlertScreen> createState() => _CrashAlertScreenState();
}

class _CrashAlertScreenState extends State<CrashAlertScreen>
    with TickerProviderStateMixin {
  int _countdownSeconds = 30;

  final EmergencyService _emergencyService = EmergencyService();
  final ContactsService _contactsService = ContactsService();
  final LocationService _locationService = LocationService();

  Timer? _countdownTimer;
  int _remaining = 30;
  bool _sending = false;
  bool _sent = false;
  bool _cancelled = false;

  Position? _currentPosition;
  List<EmergencyContact> _contacts = [];
  String? _locationError;

  late AnimationController _pulseController;
  late AnimationController _waveController;
  late AnimationController _countdownController;
  late Animation<double> _pulseAnim;
  late Animation<double> _waveAnim;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _loadData();
    _loadSettingsAndStart();
  }

  Future<void> _loadSettingsAndStart() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      int savedSeconds = prefs.getInt('alert_countdown') ?? 30;
      setState(() {
        _countdownSeconds = savedSeconds;
        _remaining = _countdownSeconds;
      });
      _countdownController.duration = Duration(seconds: _countdownSeconds);
      _countdownController.forward(from: 0);
      if (!widget.isTestMode) {
        _countdownTimer?.cancel();
        _startCountdown();
      }
    }
  }

  void _initAnimations() {
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _countdownController = AnimationController(
      vsync: this,
      duration: Duration(seconds: _countdownSeconds),
    )..forward();

    _pulseAnim = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _waveAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _waveController, curve: Curves.linear),
    );
  }

  Future<void> _loadData() async {
    // Load contacts
    _contacts = await _contactsService.loadContacts();

    // Get location in background
    try {
      final pos = await _locationService.getCurrentPosition();
      if (mounted) setState(() => _currentPosition = pos);
    } catch (_) {
      if (mounted) {
        setState(() => _locationError = 'Unable to fetch GPS location');
      }
    }
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _remaining--);
      if (_remaining <= 0) {
        timer.cancel();
        _dispatchAlert();
      }
    });
  }

  Future<void> _dispatchAlert() async {
    if (_sending || _sent || _cancelled) return;

    setState(() => _sending = true);
    _countdownTimer?.cancel();

    try {
      final result = await _emergencyService.dispatchAlert();
      if (mounted) {
        setState(() {
          _sending = false;
          _sent = true;
        });
        _showResultSnackbar(result.success, result.message);
        widget.onAlertSent();
        await Future.delayed(const Duration(seconds: 3));
        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        _showResultSnackbar(false, 'Failed to send alert: $e');
      }
    }
  }

  void _cancelAlert() {
    _countdownTimer?.cancel();
    setState(() => _cancelled = true);
    widget.onAlertDismissed();
    Navigator.of(context).pop();
  }

  void _showResultSnackbar(bool success, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            success ? AppTheme.accentGreen : AppTheme.dangerRed,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pulseController.dispose();
    _waveController.dispose();
    _countdownController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        _cancelAlert();
        return false;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0000),
        body: Stack(
          children: [
            // Animated wave background
            ...List.generate(4, (i) => _buildWaveRing(i)),

            // Main content
            SafeArea(
              child: _sent
                  ? _buildSentState()
                  : _buildAlertContent(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaveRing(int index) {
    return AnimatedBuilder(
      animation: _waveAnim,
      builder: (_, __) {
        final progress =
            ((_waveAnim.value + index * 0.25) % 1.0);
        final size = 100.0 + 400.0 * progress;
        final opacity = (1.0 - progress) * 0.15;

        return Positioned.fill(
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppTheme.dangerRed.withOpacity(opacity),
                  width: 2,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAlertContent() {
    return Column(
      children: [
        const SizedBox(height: 20),

        // TEST MODE banner
        if (widget.isTestMode)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.accentAmber.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
              border:
                  Border.all(color: AppTheme.accentAmber.withOpacity(0.5)),
            ),
            child: Text(
              '⚠️ TEST MODE — No real alert will be sent',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 12,
                color: AppTheme.accentAmber,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const SizedBox(height: 20),

                // Pulsing warning icon
                AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, __) => Transform.scale(
                    scale: _pulseAnim.value,
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.dangerRed.withOpacity(0.2),
                        border: Border.all(
                            color: AppTheme.dangerRed, width: 2.5),
                        boxShadow: AppTheme.dangerGlow,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: AppTheme.dangerRed,
                          size: 60,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // Title
                Text(
                  'CRASH DETECTED',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.dangerRed,
                    letterSpacing: 2,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Smart Helmet has detected a potential accident.',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 14,
                    color: Colors.white70,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 32),

                // Countdown ring
                if (!widget.isTestMode) _buildCountdownRing(),

                const SizedBox(height: 32),

                // GPS Status card
                _buildLocationCard(),

                const SizedBox(height: 16),

                // Emergency contacts card
                _buildContactsCard(),

                const SizedBox(height: 32),

                // Action buttons
                if (!widget.isTestMode) ...[
                  // SEND NOW button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: _sending ? null : _dispatchAlert,
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(
                          _sending ? 'Sending Alert...' : 'Send Alert Now'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.dangerRed,
                        foregroundColor: Colors.white,
                        textStyle: GoogleFonts.spaceGrotesk(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // CANCEL button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _cancelAlert,
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text("I'm Safe — Cancel Alert"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        textStyle: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  // Test mode - just close
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Close Test Alert'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Emergency services button
                TextButton.icon(
                  onPressed: () =>
                      _emergencyService.callEmergencyServices(),
                  icon: const Icon(Icons.phone_outlined,
                      size: 16, color: Colors.white54),
                  label: Text(
                    'Call Emergency Services (112)',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 13,
                      color: Colors.white54,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCountdownRing() {
    return AnimatedBuilder(
      animation: _countdownController,
      builder: (_, __) {
        return Column(
          children: [
            Text(
              'Alert sends in',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 12,
                color: Colors.white54,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 10),
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 88,
                  height: 88,
                  child: CircularProgressIndicator(
                    value: _remaining / _countdownSeconds,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation(
                        AppTheme.dangerRed),
                    strokeWidth: 6,
                  ),
                ),
                Text(
                  '$_remaining',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildLocationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          Icon(
            _currentPosition != null
                ? Icons.location_on
                : Icons.location_off,
            color: _currentPosition != null
                ? AppTheme.accentGreen
                : Colors.white38,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GPS Location',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 11,
                    color: Colors.white38,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _currentPosition != null
                      ? '${_currentPosition!.latitude.toStringAsFixed(5)}, '
                          '${_currentPosition!.longitude.toStringAsFixed(5)}'
                      : _locationError ?? 'Fetching location...',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 13,
                    color: _currentPosition != null
                        ? Colors.white
                        : Colors.white54,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (_currentPosition == null)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white38,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildContactsCard() {
    if (_contacts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.accentAmber.withOpacity(0.1),
          borderRadius: BorderRadius.circular(14),
          border:
              Border.all(color: AppTheme.accentAmber.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_outlined,
                color: AppTheme.accentAmber, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No emergency contacts configured. '
                'Please add contacts in the app settings.',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 12,
                  color: AppTheme.accentAmber,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.contact_phone_outlined,
                  color: Colors.white54, size: 16),
              const SizedBox(width: 8),
              Text(
                'Alerting ${_contacts.length} contact(s)',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 12,
                  color: Colors.white54,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._contacts.map((c) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    const Icon(Icons.person_outline,
                        size: 14, color: Colors.white38),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${c.name}  ·  ${c.phone}',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _emergencyService.callContact(c),
                      child: const Icon(Icons.call_outlined,
                          size: 16, color: AppTheme.accentGreen),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildSentState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.accentGreen.withOpacity(0.15),
                border: Border.all(color: AppTheme.accentGreen, width: 2),
              ),
              child: const Icon(Icons.check_rounded,
                  color: AppTheme.accentGreen, size: 50),
            ),
            const SizedBox(height: 24),
            Text(
              'Alert Sent',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppTheme.accentGreen,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Emergency contacts have been notified '
              'with your GPS location.',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 14,
                color: Colors.white70,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

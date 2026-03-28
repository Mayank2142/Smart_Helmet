import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';
import 'app_shell.dart';

class PermissionGateScreen extends StatefulWidget {
  const PermissionGateScreen({super.key});

  @override
  State<PermissionGateScreen> createState() => _PermissionGateScreenState();
}

class _PermissionGateScreenState extends State<PermissionGateScreen> {
  final PermissionService _permissionService = PermissionService();
  PermissionSummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    final summary = await _permissionService.status();
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });

    if (summary.allGranted) {
      _goNext();
    }
  }

  Future<void> _requestPermissions() async {
    setState(() => _loading = true);
    final summary = await _permissionService.requestAll();
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
    if (summary.allGranted) _goNext();
  }

  void _goNext() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AppShell()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Permissions Required',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 28,
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Smart Helmet needs location, phone and SMS permissions to protect you during crashes.',
                style: GoogleFonts.spaceGrotesk(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 24),
              if (summary != null) ...[
                _tile('Location', summary.location.isGranted),
                _tile('Phone', summary.phone.isGranted),
                _tile('SMS', summary.sms.isGranted),
                if (summary.anyPermanentlyDenied)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextButton(
                      onPressed: _permissionService.openSettings,
                      child: const Text('Open App Settings'),
                    ),
                  ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _loading ? null : _requestPermissions,
                  child: _loading
                      ? const CircularProgressIndicator()
                      : const Text('Grant Permissions'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(String label, bool granted) {
    return Card(
      color: AppTheme.surfaceCard,
      child: ListTile(
        title: Text(label),
        trailing: Icon(
          granted ? Icons.check_circle : Icons.error_outline,
          color: granted ? AppTheme.accentGreen : AppTheme.dangerRed,
        ),
      ),
    );
  }
}

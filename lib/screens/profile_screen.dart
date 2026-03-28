import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final PermissionService _permissionService = PermissionService();
  PermissionSummary? _summary;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final summary = await _permissionService.status();
    if (mounted) setState(() => _summary = summary);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      backgroundColor: AppTheme.darkBackground,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Smart Helmet User',
            style: GoogleFonts.spaceGrotesk(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Card(
            color: AppTheme.surfaceCard,
            child: ListTile(
              title: const Text('Permissions'),
              subtitle: Text(_summary == null
                  ? 'Checking...'
                  : _summary!.allGranted
                      ? 'All required permissions granted'
                      : 'Some permissions are missing'),
              trailing: IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _load,
              ),
            ),
          ),
          Card(
            color: AppTheme.surfaceCard,
            child: ListTile(
              title: const Text('Open App Settings'),
              subtitle: const Text('Enable permissions if they were permanently denied'),
              onTap: _permissionService.openSettings,
            ),
          ),
        ],
      ),
    );
  }
}

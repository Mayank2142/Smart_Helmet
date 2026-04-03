import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../models/emergency_contact.dart';
import '../services/contacts_service.dart';
import '../services/emergency_service.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  final ContactsService _contactsService = ContactsService();
  final EmergencyService _emergencyService = EmergencyService();

  List<EmergencyContact> _contacts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() => _loading = true);
    _contacts = await _contactsService.loadContacts();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addOrEditContact([EmergencyContact? existing]) async {
    final result = await showModalBottomSheet<EmergencyContact>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ContactFormSheet(contact: existing),
    );

    if (result != null) {
      List<EmergencyContact> updated;
      if (existing != null) {
        updated = await _contactsService.updateContact(result);
      } else {
        updated = await _contactsService.addContact(result);
      }
      if (mounted) setState(() => _contacts = updated);
    }
  }

  Future<void> _deleteContact(EmergencyContact contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceCard,
        title: Text(
          'Remove Contact',
          style: GoogleFonts.spaceGrotesk(color: AppTheme.textPrimary),
        ),
        content: Text(
          'Remove ${contact.name} from emergency contacts?',
          style: GoogleFonts.spaceGrotesk(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: GoogleFonts.spaceGrotesk(
                    color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Remove',
                style: GoogleFonts.spaceGrotesk(
                    color: AppTheme.dangerRed,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final updated = await _contactsService.deleteContact(contact.id);
      if (mounted) setState(() => _contacts = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      appBar: AppBar(
        title: const Text('Emergency Contacts'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline,
                color: AppTheme.primaryCyan),
            onPressed: () => _addOrEditContact(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Info banner
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryCyan.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: AppTheme.primaryCyan.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    color: AppTheme.primaryCyan, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'These contacts will receive an SMS with your GPS location when a crash is detected.',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // List
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: AppTheme.primaryCyan))
                : _contacts.isEmpty
                    ? _buildEmptyState()
                    : _buildContactList(),
          ),

          // Add button
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () => _addOrEditContact(),
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Add Emergency Contact'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.contact_phone_outlined,
              size: 64, color: AppTheme.textMuted),
          const SizedBox(height: 16),
          Text(
            'No Emergency Contacts',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add contacts who will be notified\nif a crash is detected.',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 13,
              color: AppTheme.textMuted,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildContactList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _contacts.length,
      itemBuilder: (_, i) {
        final contact = _contacts[i];
        return _ContactTile(
          contact: contact,
          onEdit: () => _addOrEditContact(contact),
          onDelete: () => _deleteContact(contact),
          onCall: () => _emergencyService.callContact(contact),
        );
      },
    );
  }
}

// ── Contact Tile ──────────────────────────────────────────────────────────────

class _ContactTile extends StatelessWidget {
  final EmergencyContact contact;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onCall;

  const _ContactTile({
    required this.contact,
    required this.onEdit,
    required this.onDelete,
    required this.onCall,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.dividerColor),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.primaryCyan.withOpacity(0.1),
            border: Border.all(
                color: AppTheme.primaryCyan.withOpacity(0.3)),
          ),
          child: Center(
            child: Text(
              contact.name.isNotEmpty
                  ? contact.name[0].toUpperCase()
                  : '?',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryCyan,
              ),
            ),
          ),
        ),
        title: Text(
          contact.name,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              contact.phone,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
            if (contact.relation != null && contact.relation!.isNotEmpty)
              Text(
                contact.relation!,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.call_outlined,
                  color: AppTheme.accentGreen, size: 20),
              onPressed: onCall,
              tooltip: 'Call',
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined,
                  color: AppTheme.textSecondary, size: 20),
              onPressed: onEdit,
              tooltip: 'Edit',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  color: AppTheme.dangerRed, size: 20),
              onPressed: onDelete,
              tooltip: 'Delete',
            ),
          ],
        ),
      ),
    );
  }
}

// ── Contact Form Bottom Sheet ─────────────────────────────────────────────────

class _ContactFormSheet extends StatefulWidget {
  final EmergencyContact? contact;
  const _ContactFormSheet({this.contact});

  @override
  State<_ContactFormSheet> createState() => _ContactFormSheetState();
}

class _ContactFormSheetState extends State<_ContactFormSheet> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _relationController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    if (widget.contact != null) {
      _nameController.text = widget.contact!.name;
      _phoneController.text = widget.contact!.phone;
      _relationController.text = widget.contact!.relation ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _relationController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final contactsService = ContactsService();
    final contact = EmergencyContact(
      id: widget.contact?.id ?? contactsService.generateId(),
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      relation: _relationController.text.trim().isEmpty
          ? null
          : _relationController.text.trim(),
    );
    Navigator.pop(context, contact);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.contact != null;
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceDark,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.textMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            Text(
              isEditing ? 'Edit Contact' : 'Add Emergency Contact',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 20),

            TextFormField(
              controller: _nameController,
              style:
                  GoogleFonts.spaceGrotesk(color: AppTheme.textPrimary),
              decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(Icons.person_outline,
                    color: AppTheme.textSecondary),
              ),
              validator: (v) =>
                  v == null || v.isEmpty ? 'Name is required' : null,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _phoneController,
              style:
                  GoogleFonts.spaceGrotesk(color: AppTheme.textPrimary),
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                prefixIcon: Icon(Icons.phone_outlined,
                    color: AppTheme.textSecondary),
                hintText: '+91 9876543210',
              ),
              keyboardType: TextInputType.phone,
              maxLength: 15,
              validator: (v) {
                if (v == null || v.isEmpty) return 'Phone is required';
                if (v.replaceAll(RegExp(r'[^\d]'), '').length < 7) {
                  return 'Enter a valid phone number';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _relationController,
              style:
                  GoogleFonts.spaceGrotesk(color: AppTheme.textPrimary),
              decoration: const InputDecoration(
                labelText: 'Relation (optional)',
                prefixIcon: Icon(Icons.group_outlined,
                    color: AppTheme.textSecondary),
                hintText: 'e.g. Parent, Friend, Spouse',
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _submit,
                icon: Icon(isEditing ? Icons.save_outlined : Icons.add),
                label: Text(isEditing ? 'Save Changes' : 'Add Contact'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

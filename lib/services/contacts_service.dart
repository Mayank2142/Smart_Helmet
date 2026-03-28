import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/emergency_contact.dart';

class ContactsService {
  static final ContactsService _instance = ContactsService._internal();
  factory ContactsService() => _instance;
  ContactsService._internal();

  static const String _storageKey = 'emergency_contacts';

  // ── Load all contacts ───────────────────────────────────────────────────
  Future<List<EmergencyContact>> loadContacts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString(_storageKey);
      if (json == null) return [];
      final list = jsonDecode(json) as List;
      return list
          .map((e) => EmergencyContact.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // ── Save all contacts ───────────────────────────────────────────────────
  Future<void> saveContacts(List<EmergencyContact> contacts) async {
    final prefs = await SharedPreferences.getInstance();
    final json = jsonEncode(contacts.map((c) => c.toMap()).toList());
    await prefs.setString(_storageKey, json);
  }

  // ── Add a new contact ───────────────────────────────────────────────────
  Future<List<EmergencyContact>> addContact(EmergencyContact contact) async {
    final contacts = await loadContacts();
    contacts.add(contact);
    await saveContacts(contacts);
    return contacts;
  }

  // ── Update existing contact ─────────────────────────────────────────────
  Future<List<EmergencyContact>> updateContact(
      EmergencyContact updated) async {
    final contacts = await loadContacts();
    final index = contacts.indexWhere((c) => c.id == updated.id);
    if (index != -1) {
      contacts[index] = updated;
      await saveContacts(contacts);
    }
    return contacts;
  }

  // ── Delete a contact ────────────────────────────────────────────────────
  Future<List<EmergencyContact>> deleteContact(String id) async {
    final contacts = await loadContacts();
    contacts.removeWhere((c) => c.id == id);
    await saveContacts(contacts);
    return contacts;
  }

  // ── Generate unique ID ──────────────────────────────────────────────────
  String generateId() =>
      DateTime.now().millisecondsSinceEpoch.toString();
}

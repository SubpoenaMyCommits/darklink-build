import 'dart:convert';

import '../domain/contact.dart';
import 'private_store.dart';

class ContactRepository {
  ContactRepository(this._store);

  final PrivateStore _store;
  static const _key = 'darklink.contacts.v1';

  Future<List<Contact>> load() async {
    final raw = await _store.read(_key);
    if (raw == null) return const [];
    final rows = jsonDecode(raw) as List<dynamic>;
    final contacts = rows
        .map((row) => Contact.fromJson(row as Map<String, dynamic>))
        .toList();
    if (contacts.map((contact) => contact.id).toSet().length !=
        contacts.length) {
      throw const FormatException('Duplicate stored contact IDs.');
    }
    return List.unmodifiable(contacts);
  }

  Future<void> replaceAll(List<Contact> contacts) async {
    final ids = contacts.map((contact) => contact.id).toSet();
    if (ids.length != contacts.length) {
      throw ArgumentError('Duplicate contact IDs.');
    }
    await _store.write(
      _key,
      jsonEncode(contacts.map((contact) => contact.toJson()).toList()),
    );
  }

  Future<void> clear() => _store.delete(_key);
}

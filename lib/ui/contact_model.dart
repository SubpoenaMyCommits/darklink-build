import 'package:flutter/foundation.dart';

import '../data/contact_repository.dart';
import '../domain/contact.dart';

class ContactModel extends ChangeNotifier {
  ContactModel(this._repository);

  final ContactRepository _repository;
  List<Contact> _contacts = const [];
  bool _busy = false;
  bool _loaded = false;
  bool _failed = false;
  bool _disposed = false;

  List<Contact> get contacts => _contacts;
  bool get busy => _busy;
  bool get loaded => _loaded;
  bool get failed => _failed;

  Future<void> load() => _run(() async {
    _contacts = await _repository.load();
    _loaded = true;
  });

  Future<void> save(Contact contact) async {
    if (!_loaded) return;
    await _run(() async {
      final next = [
        for (final existing in _contacts)
          if (existing.id != contact.id) existing,
        contact,
      ];
      await _repository.replaceAll(next);
      _contacts = List.unmodifiable(next);
    });
  }

  Future<void> remove(String id) async {
    if (!_loaded) return;
    await _run(() async {
      final next = _contacts.where((contact) => contact.id != id).toList();
      await _repository.replaceAll(next);
      _contacts = List.unmodifiable(next);
    });
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy || _disposed) return;
    _busy = true;
    _failed = false;
    notifyListeners();
    try {
      await operation();
    } catch (_) {
      _failed = true;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

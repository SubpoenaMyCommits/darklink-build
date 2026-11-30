import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/data/contact_repository.dart';
import 'package:notoryx_darklink/data/private_store.dart';
import 'package:notoryx_darklink/domain/contact.dart';

class MemoryStore implements PrivateStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  test('duplicate stored IDs fail closed', () async {
    final store = MemoryStore();
    store.values['darklink.contacts.v1'] =
        '[{"id":"1","name":"Alice"},{"id":"1","name":"Bob"}]';
    final repository = ContactRepository(store);
    await expectLater(repository.load(), throwsFormatException);
  });

  test('contacts round trip and can be cleared', () async {
    final store = MemoryStore();
    final repository = ContactRepository(store);
    expect(await repository.load(), isEmpty);
    await repository.replaceAll([Contact(id: '1', name: 'Alice')]);
    final loaded = await ContactRepository(store).load();
    expect(loaded.single.id, '1');
    expect(loaded.single.name, 'Alice');
    await repository.clear();
    expect(await repository.load(), isEmpty);
  });

  test('duplicate IDs are rejected without overwriting records', () async {
    final repository = ContactRepository(MemoryStore());
    final contact = Contact(id: '1', name: 'Alice');
    await repository.replaceAll([contact]);
    await expectLater(
      repository.replaceAll([contact, contact]),
      throwsArgumentError,
    );
    expect((await repository.load()).length, 1);
  });
}

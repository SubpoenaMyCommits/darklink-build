import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/data/contact_repository.dart';
import 'package:notoryx_darklink/domain/contact.dart';
import 'package:notoryx_darklink/ui/contact_model.dart';

import 'contact_repository_test.dart' show MemoryStore;

void main() {
  test('contact model loads, edits and removes records', () async {
    final repository = ContactRepository(MemoryStore());
    final model = ContactModel(repository);
    addTearDown(model.dispose);
    await model.load();
    expect(model.loaded, isTrue);
    await model.save(Contact(id: '1', name: 'Alice'));
    await model.save(Contact(id: '1', name: 'Alicia'));
    expect(model.contacts.single.name, 'Alicia');
    expect((await repository.load()).single.name, 'Alicia');
    await model.remove('1');
    expect(model.contacts, isEmpty);
    expect(await repository.load(), isEmpty);
  });
}

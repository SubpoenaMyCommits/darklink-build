import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/data/conversation_repository.dart';
import 'package:notoryx_darklink/data/transport.dart';

void main() {
  test('local conversations retain separate message histories', () async {
    final repository = ConversationRepository(OfflineTransport());
    await repository.send('alice', 'Hello Alice');
    await repository.send('bob', 'Hello Bob');
    expect(repository.history('alice').single.body, 'Hello Alice');
    expect(repository.history('bob').single.body, 'Hello Bob');
    expect(repository.history('unknown'), isEmpty);
    expect(repository.contactIds, unorderedEquals(['alice', 'bob']));
  });

  test('empty messages do not create conversations', () async {
    final repository = ConversationRepository(OfflineTransport());
    await repository.send('alice', ' ');
    expect(repository.contactIds, isEmpty);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/data/message_repository.dart';
import 'package:notoryx_darklink/data/transport.dart';
import 'package:notoryx_darklink/domain/message.dart';

void main() {
  test('offline messages are never represented as delivered', () async {
    final repository = MessageRepository(OfflineTransport());
    await repository.send('  hello  ');
    expect(repository.messages.single.body, 'hello');
    expect(repository.messages.single.state, DeliveryState.localOnly);
  });

  test('blank messages are ignored', () async {
    final repository = MessageRepository(OfflineTransport());
    await repository.send('  ');
    expect(repository.messages, isEmpty);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/data/message_repository.dart';
import 'package:notoryx_darklink/data/transport.dart';
import 'package:notoryx_darklink/domain/message.dart';

class FailingTransport implements MessageTransport {
  @override
  Future<DeliveryState> send(Message message) async {
    throw StateError('Transport unavailable');
  }
}

void main() {
  test('failed sends retain message and never claim delivery', () async {
    final repository = MessageRepository(FailingTransport());
    await expectLater(repository.send('hello'), throwsStateError);
    expect(repository.messages.single.body, 'hello');
    expect(repository.messages.single.state, DeliveryState.failed);
  });

  test('parallel local sends retain submission order', () async {
    final repository = MessageRepository(OfflineTransport());
    await Future.wait([repository.send('first'), repository.send('second')]);
    expect(repository.messages.map((message) => message.body), [
      'first',
      'second',
    ]);
  });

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

import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/data/message_repository.dart';
import 'package:notoryx_darklink/data/transport.dart';
import 'package:notoryx_darklink/domain/message.dart';
import 'package:notoryx_darklink/ui/inbox_model.dart';

class FailingTransport implements MessageTransport {
  @override
  Future<DeliveryState> send(Message message) async {
    throw StateError('Unavailable');
  }
}

void main() {
  test('transport failure is visible and busy state resets', () async {
    final model = InboxModel(MessageRepository(FailingTransport()));
    addTearDown(model.dispose);
    await model.send('hello');
    expect(model.failed, isTrue);
    expect(model.busy, isFalse);
    expect(model.messages.single.state, DeliveryState.failed);
  });
}

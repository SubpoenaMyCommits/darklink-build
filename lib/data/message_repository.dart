import '../domain/message.dart';
import 'transport.dart';

class MessageRepository {
  MessageRepository(this.transport);
  final MessageTransport transport;
  final List<Message> _messages = [];
  int _sequence = 0;

  List<Message> get messages => List.unmodifiable(_messages);

  Future<void> send(String body) async {
    final text = body.trim();
    if (text.isEmpty) return;
    final timestamp = DateTime.now().toUtc();
    final message = Message(
      id: '${timestamp.microsecondsSinceEpoch}-${_sequence++}',
      body: text,
      createdAt: timestamp,
    );
    final index = _messages.length;
    _messages.add(_withState(message, DeliveryState.queued));
    try {
      final state = await transport.send(message);
      _messages[index] = _withState(message, state);
    } catch (_) {
      _messages[index] = _withState(message, DeliveryState.failed);
      rethrow;
    }
  }

  Message _withState(Message message, DeliveryState state) => Message(
    id: message.id,
    body: message.body,
    createdAt: message.createdAt,
    state: state,
  );
}

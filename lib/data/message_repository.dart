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
    final state = await transport.send(message);
    _messages.add(
      Message(
        id: message.id,
        body: message.body,
        createdAt: message.createdAt,
        state: state,
      ),
    );
  }
}

import '../domain/message.dart';
import 'message_repository.dart';
import 'transport.dart';

/// Independent, in-memory conversation histories for the offline alpha.
class ConversationRepository {
  ConversationRepository(this._transport);

  final MessageTransport _transport;
  final Map<String, MessageRepository> _conversations = {};

  Iterable<String> get contactIds => List.unmodifiable(_conversations.keys);

  List<Message> history(String contactId) =>
      _conversations[contactId]?.messages ?? const [];

  void remove(String contactId) => _conversations.remove(contactId.trim());

  MessageRepository forContact(String contactId) {
    final id = contactId.trim();
    if (id.isEmpty) throw ArgumentError('Contact ID is required.');
    return _conversations.putIfAbsent(id, () => MessageRepository(_transport));
  }

  Future<void> send(String contactId, String body) async {
    final id = contactId.trim();
    if (id.isEmpty) throw ArgumentError('Contact ID is required.');
    if (body.trim().isEmpty) return;
    await forContact(id).send(body);
  }
}

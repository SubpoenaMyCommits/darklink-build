import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import 'data/contact_repository.dart';
import 'data/conversation_repository.dart';
import 'data/message_repository.dart';
import 'data/private_store.dart';
import 'data/transport.dart';
import 'ui/contact_model.dart';
import 'ui/contact_screen.dart';
import 'ui/home.dart';
import 'ui/inbox_model.dart';

void main() => runApp(const DarklinkApp());

class DarklinkApp extends StatelessWidget {
  const DarklinkApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'NOTORYX DARKLINK',
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFE8E8E8),
        surface: Color(0xFF242424),
      ),
      scaffoldBackgroundColor: const Color(0xFF080808),
      useMaterial3: true,
    ),
    home: Platform.isMacOS ? const DarklinkHome() : const InboxScreen(),
  );
}

class InboxScreen extends StatefulWidget {
  const InboxScreen({
    super.key,
    this.repository,
    this.title = 'NOTORYX DARKLINK',
  });

  final MessageRepository? repository;
  final String title;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  late final _model = InboxModel(
    widget.repository ?? MessageRepository(OfflineTransport()),
  );
  final _conversations = ConversationRepository(OfflineTransport());
  final _contacts = ContactModel(ContactRepository(SessionPrivateStore()));
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _contacts.dispose();
    _controller.dispose();
    _model.dispose();
    super.dispose();
  }

  Widget _contactsButton(BuildContext context) => IconButton(
    tooltip: 'Contacts',
    icon: const Icon(Icons.contacts_outlined),
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContactScreen(
          model: _contacts,
          onRemove: _conversations.remove,
          onOpen: (contact) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => InboxScreen(
                title: contact.name,
                repository: _conversations.forContact(contact.id),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: widget.repository == null ? [_contactsButton(context)] : null,
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _model,
        builder: (context, _) => Column(
          children: [
            const ListTile(
              leading: Icon(Icons.link_off),
              title: Text('OFFLINE • ALPHA'),
              subtitle: Text('Local demo only. No radio transmission.'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                decoration: const InputDecoration(labelText: 'Search messages'),
                onChanged: (value) => setState(() => _query = value.trim()),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (_model.messages.isEmpty)
                    const ListTile(
                      title: Text('No messages yet'),
                      subtitle: Text('Add a local message to begin.'),
                    ),
                  if (_model.messages.isNotEmpty &&
                      !_model.messages.any(
                        (message) => message.body.toLowerCase().contains(
                          _query.toLowerCase(),
                        ),
                      ))
                    const ListTile(title: Text('No matching messages')),
                  for (final message in _model.messages)
                    if (message.body.toLowerCase().contains(
                      _query.toLowerCase(),
                    ))
                      ListTile(
                        title: Text(message.body),
                        subtitle: Text(message.state.name),
                      ),
                ],
              ),
            ),
            if (_model.failed) const Text('Message could not be saved.'),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        labelText: 'Local message',
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _model.busy
                        ? null
                        : () async {
                            final text = _controller.text;
                            await _model.send(text);
                            if (!mounted) return;
                            if (!_model.failed && _controller.text == text) {
                              _controller.clear();
                            }
                          },
                    child: const Text('Add'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

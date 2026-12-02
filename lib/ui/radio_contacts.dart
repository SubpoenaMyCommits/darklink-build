import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/radio_message_repository.dart';
import 'radio_chat.dart';

class RadioContacts extends StatefulWidget {
  const RadioContacts({super.key});

  @override
  State<RadioContacts> createState() => _RadioContactsState();
}

class _RadioContactsState extends State<RadioContacts> {
  static const _commands = MethodChannel('darklink/companion');
  late final _events = const EventChannel(
    'darklink/radioContacts',
  ).receiveBroadcastStream();
  final _repo = RadioMessageRepository();
  String? _commandError;

  @override
  void initState() {
    super.initState();
    _repo.start();
  }

  @override
  void dispose() {
    _repo.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _commandError = null);
    try {
      await _commands.invokeMethod<void>('refreshContacts');
    } on PlatformException {
      if (mounted) setState(() => _commandError = 'Could not start refresh.');
    }
  }

  void _openChat(String contactKey, String contactName) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          body: RadioChat(
            repository: _repo,
            contactKey: contactKey,
            contactName: contactName,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<dynamic>(
    stream: _events,
    builder: (context, event) {
      final state = event.data as Map?;
      final connected = state?['connected'] == true;
      final loading = state?['loading'] == true;
      final messagingReady = state?['messagingReady'] == true;
      final contacts = state?['contacts'] as List?;
      final error = state?['error'] as String? ?? _commandError;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Radio contacts'),
          if (event.hasError)
            const Text('Companion connection unavailable.')
          else if (state == null || loading)
            const LinearProgressIndicator()
          else if (!connected)
            const Text('Select a USB device in the Companion menu.'),
          if (connected && !messagingReady)
            const Text('Waiting for messaging…'),
          if (error != null) Text(error),
          TextButton(
            onPressed: connected && !loading ? _refresh : null,
            child: const Text('Refresh radio contacts'),
          ),
          if (contacts != null && !connected)
            const Text('Last completed refresh'),
          if (contacts != null && contacts.isEmpty)
            const Text('No radio contacts'),
          for (final contact in contacts ?? const [])
            ListTile(
              title: Text(
                contact['name'] == ''
                    ? 'Unnamed contact'
                    : contact['name'] as String,
              ),
              subtitle: SelectableText(contact['id'] as String),
              trailing: messagingReady ? const Icon(Icons.chevron_right) : null,
              onTap: messagingReady
                  ? () => _openChat(
                      contact['id'] as String,
                      contact['name'] as String,
                    )
                  : null,
            ),
        ],
      );
    },
  );
}

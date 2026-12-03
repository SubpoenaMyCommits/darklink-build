import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/radio_message_repository.dart';
import '../domain/radio_message.dart';
import 'radio_chat.dart';

class DarklinkHome extends StatefulWidget {
  const DarklinkHome({super.key});

  @override
  State<DarklinkHome> createState() => _DarklinkHomeState();
}

class _DarklinkHomeState extends State<DarklinkHome> {
  static const _commands = MethodChannel('darklink/companion');
  static const _contactChannel = EventChannel('darklink/radioContacts');

  final _repo = RadioMessageRepository();
  StreamSubscription<dynamic>? _contactSub;
  StreamSubscription<Map<String, List<RadioMessage>>>? _msgSub;

  bool _connected = false;
  bool _loading = false;
  bool _messagingReady = false;
  String? _status;
  String? _contactError;
  List<_Contact> _contacts = const [];
  Map<String, List<RadioMessage>> _allMessages = const {};
  String? _selectedKey;
  String? _selectedName;

  @override
  void initState() {
    super.initState();
    _repo.start();
    _contactSub = _contactChannel.receiveBroadcastStream().listen(
      _onContactEvent,
      onError: (_) {},
    );
    _msgSub = _repo.allMessages.listen((msgs) {
      if (mounted) setState(() => _allMessages = msgs);
    });
  }

  @override
  void dispose() {
    _contactSub?.cancel();
    _msgSub?.cancel();
    _repo.dispose();
    super.dispose();
  }

  void _onContactEvent(dynamic event) {
    final state = event as Map?;
    if (!mounted || state == null) return;
    setState(() {
      _connected = state['connected'] == true;
      _loading = state['loading'] == true;
      _messagingReady = state['messagingReady'] == true;
      _status = state['status'] as String?;
      _contactError = state['error'] as String?;
      final raw = state['contacts'] as List?;
      if (raw != null) {
        _contacts = raw.map((c) {
          final m = c as Map;
          return _Contact(
            key: m['id'] as String? ?? '',
            name: m['name'] as String? ?? '',
          );
        }).toList();
      }
    });
  }

  Future<void> _refresh() async {
    setState(() => _contactError = null);
    try {
      await _commands.invokeMethod<void>('refreshContacts');
    } on PlatformException {
      if (mounted) setState(() => _contactError = 'Could not start refresh.');
    }
  }

  static String _normalize(String key) =>
      key.length > 12 ? key.substring(0, 12) : key;

  List<_Contact> get _sortedContacts {
    final out = [..._contacts];
    out.sort((a, b) {
      final msgsA = _allMessages[_normalize(a.key)];
      final msgsB = _allMessages[_normalize(b.key)];
      final tsA = msgsA != null && msgsA.isNotEmpty ? msgsA.last.timestamp : -1;
      final tsB = msgsB != null && msgsB.isNotEmpty ? msgsB.last.timestamp : -1;
      if (tsA != tsB) return tsB.compareTo(tsA);
      return a.displayName.compareTo(b.displayName);
    });
    return out;
  }

  Color _avatarColor(String key) {
    if (key.isEmpty) return Colors.grey;
    final hash = key.codeUnits.fold(0, (h, c) => h ^ c);
    final hue = (hash * 137.5) % 360.0;
    return HSLColor.fromAHSL(1, hue, 0.6, 0.45).toColor();
  }

  RadioMessage? _lastMessage(String key) {
    final msgs = _allMessages[_normalize(key)];
    return msgs != null && msgs.isNotEmpty ? msgs.last : null;
  }

  String _preview(RadioMessage msg) {
    final prefix = msg.outgoing ? 'You: ' : '';
    final text = '$prefix${msg.text.replaceAll('\n', ' ')}';
    return text.length > 48 ? '${text.substring(0, 45)}...' : text;
  }

  String _formatTime(int unix) {
    if (unix <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(unix * 1000);
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }
    if (now.difference(dt).inDays < 7) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return days[dt.weekday - 1];
    }
    return '${dt.month}/${dt.day}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final contacts = _sortedContacts;

    return Scaffold(
      body: Row(
        children: [
          // ── Left sidebar: status + contact list ──────────────────────────
          SizedBox(
            width: 260,
            child: Column(
              children: [
                // Status strip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  color: cs.surface,
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _connected
                              ? (_messagingReady
                                    ? const Color(0xFF4CAF50)
                                    : const Color(0xFFFF9800))
                              : const Color(0xFF666666),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _status ??
                              (_connected ? 'Connected' : 'No radio connected'),
                          style: theme.textTheme.labelSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                // Header row: "CONTACTS" label + refresh button
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Text(
                        'CONTACTS',
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.2,
                          color: cs.onSurface.withAlpha(128),
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          iconSize: 16,
                          onPressed: _connected && !_loading ? _refresh : null,
                          icon: const Icon(Icons.refresh),
                          tooltip: 'Refresh contacts',
                        ),
                      ),
                    ],
                  ),
                ),
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                const Divider(height: 1),
                // Contact list
                Expanded(child: _buildContactList(context, contacts)),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          // ── Right pane: chat or empty state ──────────────────────────────
          Expanded(
            child: _selectedKey != null
                ? RadioChat(
                    key: ValueKey(_selectedKey),
                    repository: _repo,
                    contactKey: _selectedKey!,
                    contactName: _selectedName ?? '',
                    showBackButton: false,
                    messagingReady: _messagingReady,
                  )
                : _ChatEmptyState(
                    connected: _connected,
                    messagingReady: _messagingReady,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactList(BuildContext context, List<_Contact> contacts) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (_contactError != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          _contactError!,
          style: theme.textTheme.bodySmall?.copyWith(color: cs.error),
        ),
      );
    }
    if (!_connected) {
      return _ConnectHint(theme: theme);
    }
    if (contacts.isEmpty) {
      return _EmptyContactList(theme: theme);
    }
    return ListView.builder(
      itemCount: contacts.length,
      itemBuilder: (_, i) {
        final c = contacts[i];
        final last = _lastMessage(c.key);
        final selected = c.key == _selectedKey;
        return ListTile(
          dense: true,
          selected: selected,
          selectedTileColor: cs.primaryContainer.withAlpha(38),
          leading: CircleAvatar(
            radius: 18,
            backgroundColor: _avatarColor(c.key),
            child: Text(
              c.displayName[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            c.displayName,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: last != null ? FontWeight.w600 : FontWeight.normal,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: last != null
              ? Text(
                  _preview(last),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurface.withAlpha(153),
                  ),
                )
              : null,
          trailing: last != null
              ? Text(
                  _formatTime(last.timestamp),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.onSurface.withAlpha(128),
                  ),
                )
              : null,
          onTap: _messagingReady
              ? () => setState(() {
                  _selectedKey = c.key;
                  _selectedName = c.name;
                })
              : null,
        );
      },
    );
  }
}

class _Contact {
  const _Contact({required this.key, required this.name});
  final String key;
  final String name;
  String get displayName => name.isEmpty ? 'Unnamed' : name;
}

class _ConnectHint extends StatelessWidget {
  const _ConnectHint({required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.usb,
            size: 36,
            color: theme.colorScheme.onSurface.withAlpha(77),
          ),
          const SizedBox(height: 12),
          Text(
            'Open Companion to connect a radio.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withAlpha(128),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyContactList extends StatelessWidget {
  const _EmptyContactList({required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        'No contacts found.\nTap refresh to load from radio.',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurface.withAlpha(128),
        ),
      ),
    );
  }
}

class _ChatEmptyState extends StatelessWidget {
  const _ChatEmptyState({
    required this.connected,
    required this.messagingReady,
  });
  final bool connected;
  final bool messagingReady;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = !connected
        ? 'Connect a radio to start messaging.'
        : !messagingReady
        ? 'Waiting for radio to be ready...'
        : 'Select a contact to start a conversation.';
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 52,
            color: theme.colorScheme.onSurface.withAlpha(51),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withAlpha(102),
            ),
          ),
        ],
      ),
    );
  }
}

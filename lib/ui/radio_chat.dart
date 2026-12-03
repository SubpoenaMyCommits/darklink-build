import 'dart:async';
import 'package:flutter/material.dart';
import '../data/radio_message_repository.dart';
import '../domain/radio_message.dart';

class RadioChat extends StatefulWidget {
  const RadioChat({
    super.key,
    required this.repository,
    required this.contactKey,
    required this.contactName,
    this.showBackButton = true,
    this.messagingReady = true,
  });

  final RadioMessageRepository repository;
  final String contactKey;
  final String contactName;
  final bool showBackButton;
  final bool messagingReady;

  @override
  State<RadioChat> createState() => _RadioChatState();
}

class _RadioChatState extends State<RadioChat> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  StreamSubscription<List<RadioMessage>>? _sub;
  List<RadioMessage> _messages = const [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _messages = widget.repository.currentFor(widget.contactKey);
    _sub = widget.repository.messagesFor(widget.contactKey).listen((msgs) {
      if (mounted) {
        setState(() => _messages = msgs);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending || !widget.messagingReady) return;
    setState(() => _sending = true);
    _input.clear();
    await widget.repository.send(widget.contactKey, text);
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              if (widget.showBackButton) ...[
                BackButton(onPressed: () => Navigator.of(context).pop()),
                const SizedBox(width: 4),
              ] else
                const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.contactName.isEmpty
                      ? 'Unnamed contact'
                      : widget.contactName,
                  style: Theme.of(context).textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        if (!widget.messagingReady)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            color: Theme.of(context).colorScheme.surface,
            child: Text(
              'Waiting for radio...',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: const Color(0xFFFF9800)),
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: _messages.isEmpty
              ? const Center(child: Text('No messages yet'))
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(8),
                  itemCount: _messages.length,
                  itemBuilder: (_, i) => _MessageTile(message: _messages[i]),
                ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  decoration: const InputDecoration(
                    hintText: 'Message',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  maxLines: null,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _sending || !widget.messagingReady ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                tooltip: 'Send',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({required this.message});
  final RadioMessage message;

  @override
  Widget build(BuildContext context) {
    final outgoing = message.outgoing;
    return Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: outgoing
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: outgoing
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(message.text),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatTs(message.timestamp),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                if (outgoing) ...[
                  const SizedBox(width: 4),
                  Icon(
                    _stateIcon(message.state),
                    size: 12,
                    color: Theme.of(context).textTheme.labelSmall?.color,
                  ),
                ],
                if (!outgoing && message.snr != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    'SNR ${message.snr!.toStringAsFixed(1)}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _stateIcon(RadioMessageState s) => switch (s) {
    RadioMessageState.pending => Icons.schedule,
    RadioMessageState.sent => Icons.done,
    RadioMessageState.acked => Icons.done_all,
    RadioMessageState.received => Icons.download_done,
  };

  String _formatTs(int unix) {
    final dt = DateTime.fromMillisecondsSinceEpoch(unix * 1000);
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

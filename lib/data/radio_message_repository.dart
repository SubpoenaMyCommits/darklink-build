import 'dart:async';
import 'package:flutter/services.dart';
import '../domain/radio_message.dart';

// In-memory store keyed by the first 12 hex chars of the contact's public key.
// Listens on darklink/radioMessages and exposes a per-contact message stream.
class RadioMessageRepository {
  static const _events = EventChannel('darklink/radioMessages');
  static const _commands = MethodChannel('darklink/companion');

  final _messagesById = <String, List<RadioMessage>>{};
  final _controller =
      StreamController<Map<String, List<RadioMessage>>>.broadcast();
  StreamSubscription<dynamic>? _sub;
  int _idCounter = 0;

  // Normalise any key to its first 12 hex chars so outgoing (full key) and
  // incoming (senderKeyPrefix, 12 chars) end up in the same thread.
  static String _normalize(String key) =>
      key.length > 12 ? key.substring(0, 12) : key;

  Stream<Map<String, List<RadioMessage>>> get allMessages => _controller.stream;

  Map<String, List<RadioMessage>> get currentMessages =>
      Map.unmodifiable(_messagesById);

  Stream<List<RadioMessage>> messagesFor(String contactKey) {
    final k = _normalize(contactKey);
    return _controller.stream.map((snap) => snap[k] ?? const []);
  }

  List<RadioMessage> currentFor(String contactKey) {
    final k = _normalize(contactKey);
    return List.unmodifiable(_messagesById[k] ?? const []);
  }

  void start() {
    _sub ??= _events.receiveBroadcastStream().listen(_handle, onError: (_) {});
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  Future<bool> send(String recipientKey, String text) async {
    final keyPrefix = _normalize(recipientKey);
    final id = 'out-${_idCounter++}';
    final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    _upsert(
      keyPrefix,
      RadioMessage(
        id: id,
        text: text,
        timestamp: ts,
        state: RadioMessageState.pending,
        outgoing: true,
        recipientKey: recipientKey,
      ),
    );
    final ok =
        await _commands.invokeMethod<bool>('sendMessage', {
          'recipientKey': recipientKey,
          'text': text,
        }) ??
        false;
    if (!ok) {
      _updateState(keyPrefix, id, RadioMessageState.sent); // best-effort
    }
    return ok;
  }

  void _handle(dynamic event) {
    final map = event as Map?;
    if (map == null) return;
    final type = map['type'] as String?;
    switch (type) {
      case 'received':
        final prefix = map['senderKeyPrefix'] as String? ?? '';
        final id = 'in-${_idCounter++}';
        _upsert(
          prefix,
          RadioMessage(
            id: id,
            text: map['text'] as String? ?? '',
            timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
            state: RadioMessageState.received,
            outgoing: false,
            senderKeyPrefix: prefix,
            snr: (map['snr'] as num?)?.toDouble(),
          ),
        );
      case 'sent':
        // Mark any pending outgoing message in its recipient thread.
        final ack = (map['ack'] as num?)?.toInt();
        if (ack != null) {
          for (final key in _messagesById.keys) {
            _updateStateByPredicate(
              key,
              (m) => m.outgoing && m.state == RadioMessageState.pending,
              RadioMessageState.sent,
            );
          }
        }
      case 'confirmed':
        for (final key in _messagesById.keys) {
          _updateStateByPredicate(
            key,
            (m) => m.outgoing && m.state == RadioMessageState.sent,
            RadioMessageState.acked,
          );
        }
    }
  }

  void _upsert(String key, RadioMessage msg) {
    _messagesById.putIfAbsent(key, () => []).add(msg);
    _controller.add(Map.unmodifiable(_messagesById));
  }

  void _updateState(String key, String id, RadioMessageState state) {
    final list = _messagesById[key];
    if (list == null) return;
    final idx = list.indexWhere((m) => m.id == id);
    if (idx < 0) return;
    list[idx] = list[idx].copyWith(state: state);
    _controller.add(Map.unmodifiable(_messagesById));
  }

  void _updateStateByPredicate(
    String key,
    bool Function(RadioMessage) test,
    RadioMessageState state,
  ) {
    final list = _messagesById[key];
    if (list == null) return;
    var changed = false;
    for (var i = 0; i < list.length; i++) {
      if (test(list[i])) {
        list[i] = list[i].copyWith(state: state);
        changed = true;
      }
    }
    if (changed) _controller.add(Map.unmodifiable(_messagesById));
  }

  void dispose() {
    stop();
    _controller.close();
  }
}

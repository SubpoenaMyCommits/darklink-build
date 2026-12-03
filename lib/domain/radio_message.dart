enum RadioMessageState { pending, sent, acked, received }

class RadioMessage {
  RadioMessage({
    required this.id,
    required this.text,
    required this.timestamp,
    required this.state,
    required this.outgoing,
    this.senderKeyPrefix,
    this.recipientKey,
    this.snr,
  });

  final String id; // local UUID for deduplication
  final String text;
  final int timestamp; // Unix seconds
  final RadioMessageState state;
  final bool outgoing;
  final String? senderKeyPrefix; // set for received messages (12 hex chars)
  final String? recipientKey; // set for outgoing messages (full key)
  final double? snr;

  RadioMessage copyWith({RadioMessageState? state}) => RadioMessage(
    id: id,
    text: text,
    timestamp: timestamp,
    state: state ?? this.state,
    outgoing: outgoing,
    senderKeyPrefix: senderKeyPrefix,
    recipientKey: recipientKey,
    snr: snr,
  );
}

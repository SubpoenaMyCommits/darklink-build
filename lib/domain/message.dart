enum DeliveryState { localOnly, queued, accepted, delivered, failed }

class Message {
  const Message({
    required this.id,
    required this.body,
    required this.createdAt,
    this.state = DeliveryState.localOnly,
  });

  final String id;
  final String body;
  final DateTime createdAt;
  final DeliveryState state;
}

import '../domain/message.dart';

abstract interface class MessageTransport {
  Future<DeliveryState> send(Message message);
}

/// Fail closed until a verified companion adapter is available.
class OfflineTransport implements MessageTransport {
  @override
  Future<DeliveryState> send(Message message) async => DeliveryState.localOnly;
}

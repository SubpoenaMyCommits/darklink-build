enum CompanionState { disconnected, connecting, ready, failed }

enum CompanionLink { bluetooth, usb, simulator }

abstract interface class CompanionConnection {
  CompanionLink get link;
  CompanionState get state;
  Future<void> connect();
  Future<void> disconnect();
}

/// Deterministic local simulator. Does not open a radio or network connection.
class SimulatedCompanionConnection implements CompanionConnection {
  SimulatedCompanionConnection({this.failConnection = false});

  final bool failConnection;
  CompanionState _state = CompanionState.disconnected;

  @override
  CompanionLink get link => CompanionLink.simulator;

  @override
  CompanionState get state => _state;

  @override
  Future<void> connect() async {
    if (_state == CompanionState.ready) return;
    _state = CompanionState.connecting;
    _state = failConnection ? CompanionState.failed : CompanionState.ready;
  }

  @override
  Future<void> disconnect() async {
    _state = CompanionState.disconnected;
  }
}

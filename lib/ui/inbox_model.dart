import 'package:flutter/foundation.dart';

import '../data/message_repository.dart';
import '../domain/message.dart';

class InboxModel extends ChangeNotifier {
  InboxModel(this._repository);
  final MessageRepository _repository;
  bool _busy = false;
  bool _failed = false;
  bool _disposed = false;

  List<Message> get messages => _repository.messages;
  bool get busy => _busy;
  bool get failed => _failed;

  Future<void> send(String text) async {
    if (_busy || _disposed || text.trim().isEmpty) return;
    _busy = true;
    _failed = false;
    notifyListeners();
    try {
      await _repository.send(text);
    } on Exception {
      _failed = true;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

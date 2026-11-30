import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'private_store.dart';

/// Errors propagate to callers; there is no plaintext fallback.
class PlatformPrivateStore implements PrivateStore {
  PlatformPrivateStore(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

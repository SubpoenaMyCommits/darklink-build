import 'package:shared_preferences/shared_preferences.dart';

class PrivacySettings {
  PrivacySettings(this._preferences);
  final SharedPreferencesAsync _preferences;

  Future<bool> get showMessagePreviews async =>
      await _preferences.getBool('show_message_previews') ?? false;

  Future<void> setMessagePreviews(bool enabled) =>
      _preferences.setBool('show_message_previews', enabled);
}

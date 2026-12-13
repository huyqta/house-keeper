import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:meta/meta.dart';

/// Small key-value store for secrets. Production uses the OS keystore
/// (Android Keystore / iOS Keychain); tests use [MemorySecretStore].
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class OsSecretStore implements SecretStore {
  const new();

  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemorySecretStore implements SecretStore {
  new([Map<String, String>? initial]) : _data = {...?initial};

  final Map<String, String> _data;

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);
}

/// The user's own Gemini settings (BYOK). The key itself is only handed to
/// the Gemini client; screens see [keyHint].
@immutable
class AiSettings {
  const new({this.apiKey, this.model});

  final String? apiKey;
  final String? model;

  bool get isReady => apiKey != null && model != null;

  /// "••••abcd" for display.
  String? get keyHint {
    final key = apiKey;
    if (key == null) return null;
    return '••••${key.substring(key.length < 4 ? 0 : key.length - 4)}';
  }

  @override
  bool operator ==(Object other) =>
      other is AiSettings && other.apiKey == apiKey && other.model == model;

  @override
  int get hashCode => Object.hash(apiKey, model);
}

class AiSettingsRepository {
  const new(this._store);

  static const _keyKey = 'gemini_api_key';
  static const _modelKey = 'gemini_model';

  final SecretStore _store;

  Future<AiSettings> load() async => AiSettings(
    apiKey: await _store.read(_keyKey),
    model: await _store.read(_modelKey),
  );

  Future<void> save({required String apiKey, required String model}) async {
    await _store.write(_keyKey, apiKey.trim());
    await _store.write(_modelKey, model);
  }

  Future<void> setModel(String model) => _store.write(_modelKey, model);

  Future<void> clear() async {
    await _store.delete(_keyKey);
    await _store.delete(_modelKey);
  }
}

import 'package:lume/core/storage/storage_client.dart';

/// In-memory [IStorageClient] for unit tests.
final class InMemoryStorageClient implements IStorageClient {
  final Map<String, String> _values = {};

  @override
  Future<bool> containsKey(String key) async => _values.containsKey(key);

  @override
  Future<void> clear() async => _values.clear();

  @override
  Future<void> deleteByPrefix(String prefix) async {
    _values.removeWhere((key, _) => key.startsWith(prefix));
  }

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}

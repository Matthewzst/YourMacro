import 'local_store_io.dart'
    if (dart.library.js_interop) 'local_store_web.dart' as impl;

abstract class LocalStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

LocalStore createLocalStore() => impl.createPlatformStore();

class InMemoryLocalStore implements LocalStore {
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      _data.remove(key);
    } else {
      _data[key] = value;
    }
  }
}

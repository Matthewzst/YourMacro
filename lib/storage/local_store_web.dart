import 'package:web/web.dart' as web;

import 'local_store.dart';

LocalStore createPlatformStore() => _WebLocalStore();

class _WebLocalStore implements LocalStore {
  @override
  Future<String?> read(String key) async {
    try {
      return web.window.localStorage.getItem('yourmacro_$key');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String? value) async {
    try {
      if (value == null) {
        web.window.localStorage.removeItem('yourmacro_$key');
      } else {
        web.window.localStorage.setItem('yourmacro_$key', value);
      }
    } catch (_) {
      // Ignore storage errors in private browsing modes
    }
  }
}

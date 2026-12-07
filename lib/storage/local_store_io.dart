import 'dart:convert';
import 'dart:io';

import 'local_store.dart';

LocalStore createPlatformStore() => _FileLocalStore();

class _FileLocalStore implements LocalStore {
  final Map<String, String> _fallback = {};

  File _resolveFile() {
    final baseDir = Platform.environment['APPDATA'] ??
        Platform.environment['HOME'] ??
        Directory.systemTemp.path;
    final dir = Directory('$baseDir${Platform.pathSeparator}YourMacro');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}session.json');
  }

  Future<Map<String, String>> _loadMap() async {
    try {
      final file = _resolveFile();
      if (!await file.exists()) {
        return Map<String, String>.from(_fallback);
      }
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
        );
      }
    } catch (_) {
      // Fallback to in-memory store when filesystem is restricted
    }
    return Map<String, String>.from(_fallback);
  }

  @override
  Future<String?> read(String key) async {
    final map = await _loadMap();
    return map[key];
  }

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      _fallback.remove(key);
    } else {
      _fallback[key] = value;
    }

    try {
      final map = await _loadMap();
      if (value == null) {
        map.remove(key);
      } else {
        map[key] = value;
      }
      final file = _resolveFile();
      await file.writeAsString(jsonEncode(map));
    } catch (_) {
      // Ignore write failures in restricted environments
    }
  }
}

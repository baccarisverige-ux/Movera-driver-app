import 'dart:convert';
import 'dart:io';

import 'package:movera/core/auth/token_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// What a phone keeps when the app is killed, in files of the local run:
/// the app's own settings and the session. Written at once, so a process
/// that is killed (SIGKILL) loses only what lived in memory.
class PhoneMemory {
  PhoneMemory(String dir) : _dir = Directory(dir)..createSync(recursive: true);

  final Directory _dir;

  File _file(String name) => File('${_dir.path}/$name.json');

  Map<String, Object?> read(String name) {
    final file = _file(name);
    return file.existsSync()
        ? jsonDecode(file.readAsStringSync()) as Map<String, Object?>
        : {};
  }

  void write(String name, Map<String, Object?> value) {
    final tmp = File('${_file(name).path}.tmp')
      ..writeAsStringSync(jsonEncode(value), flush: true);
    tmp.renameSync(_file(name).path);
  }

  void install() {
    SharedPreferencesStorePlatform.instance = _Prefs(this);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  }
}

class _Prefs extends SharedPreferencesStorePlatform {
  _Prefs(this._memory) : _all = _memory.read('prefs');

  final PhoneMemory _memory;
  final Map<String, Object?> _all;

  void _save() => _memory.write('prefs', _all);

  Map<String, Object> _with(String prefix) => {
    for (final MapEntry(:key, :value) in _all.entries)
      if (key.startsWith(prefix))
        key: value is List ? value.cast<String>() : value!,
  };

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    _all[key] = value;
    _save();
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    _all.remove(key);
    _save();
    return true;
  }

  @override
  Future<bool> clear() => clearWithPrefix('flutter.');

  @override
  Future<bool> clearWithPrefix(String prefix) async {
    _all.removeWhere((key, _) => key.startsWith(prefix));
    _save();
    return true;
  }

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) =>
      clearWithPrefix(parameters.filter.prefix);

  @override
  Future<Map<String, Object>> getAll() async => _with('flutter.');

  @override
  Future<Map<String, Object>> getAllWithPrefix(String prefix) async =>
      _with(prefix);

  @override
  Future<Map<String, Object>> getAllWithParameters(
    GetAllParameters parameters,
  ) async => _with(parameters.filter.prefix);
}

/// The session's tokens in [PhoneMemory] (a phone: Keychain, Keystore).
class FileTokenStore implements TokenStore {
  FileTokenStore(this._memory);

  final PhoneMemory _memory;

  @override
  Future<void> save({required String access, required String refresh}) async =>
      _memory.write('session', {'access': access, 'refresh': refresh});

  @override
  Future<String?> readAccess() async =>
      _memory.read('session')['access'] as String?;

  @override
  Future<String?> readRefresh() async =>
      _memory.read('session')['refresh'] as String?;

  @override
  Future<void> clear() async => _memory.write('session', {});
}

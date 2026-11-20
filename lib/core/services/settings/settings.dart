import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/services/settings/key_value_store.dart';

/// 底层存储。启动时在 ProviderScope 里用真正的存储覆盖（见 main.dart），测试里用内存存储。
final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) =>
      throw UnimplementedError('keyValueStoreProvider 需要在 ProviderScope 里覆盖'),
);

/// 设置服务：按命名空间分给各个模块和外壳。
final settingsServiceProvider = Provider<SettingsService>(
  (ref) => SettingsService(ref.watch(keyValueStoreProvider)),
);

/// 带命名空间的设置（ARCHITECTURE.md 第 7 节）。
///
/// 每个模块只能拿到自己的那一份：音乐模块写 `shuffle`，实际存的键是 `music.shuffle`，
/// 不会和别的模块冲突，也碰不到别人的设置。
class SettingsService {
  const SettingsService(this._store);

  final KeyValueStore _store;

  /// 取某个命名空间的设置。命名空间一般是模块 id，外壳自己用 `shell`。
  ScopedSettings scope(String namespace) {
    if (!RegExp(r'^[a-z][a-z0-9]*$').hasMatch(namespace)) {
      throw ArgumentError.value(namespace, 'namespace', '只能用小写字母和数字，字母开头');
    }
    return ScopedSettings._(_store, namespace);
  }
}

/// 某个命名空间里的设置。读取是同步的；类型对不上时当作没有值（返回 null），不会报错。
class ScopedSettings {
  const ScopedSettings._(this._store, this.namespace);

  final KeyValueStore _store;
  final String namespace;

  String _key(String key) => '$namespace.$key';

  String? getString(String key) => _read<String>(key);
  bool? getBool(String key) => _read<bool>(key);
  int? getInt(String key) => _read<int>(key);
  double? getDouble(String key) => _read<double>(key);

  List<String>? getStringList(String key) {
    final value = _store.get(_key(key));
    if (value is List) return value.whereType<String>().toList();
    return null;
  }

  Future<void> setString(String key, String value) =>
      _store.set(_key(key), value);
  Future<void> setBool(String key, bool value) => _store.set(_key(key), value);
  Future<void> setInt(String key, int value) => _store.set(_key(key), value);
  Future<void> setDouble(String key, double value) =>
      _store.set(_key(key), value);
  Future<void> setStringList(String key, List<String> value) =>
      _store.set(_key(key), value);

  Future<void> remove(String key) => _store.remove(_key(key));

  /// 这个命名空间里所有的键（不带前缀）
  Set<String> get keys => {
    for (final k in _store.keys)
      if (k.startsWith('$namespace.')) k.substring(namespace.length + 1),
  };

  T? _read<T>(String key) {
    final value = _store.get(_key(key));
    return value is T ? value : null;
  }
}

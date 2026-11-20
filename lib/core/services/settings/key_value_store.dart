import 'package:shared_preferences/shared_preferences.dart';

import 'package:mosaic/core/log/log.dart';

/// 最底层的键值存储。只支持 String、bool、int、double、`List<String>` 五种类型。
///
/// 平时用 [SharedPrefsKeyValueStore]（存在系统的偏好设置里）；测试里用 [MemoryKeyValueStore]。
/// 业务代码不要直接用它，用 SettingsService 拿带命名空间的 ScopedSettings。
abstract interface class KeyValueStore {
  /// 读取原始值，没有时返回 null
  Object? get(String key);

  /// 写入。[value] 只能是上面五种类型之一
  Future<void> set(String key, Object value);

  Future<void> remove(String key);

  Set<String> get keys;
}

/// 存在系统偏好设置里的实现（Windows 是 AppData 下的 JSON 文件，安卓是 DataStore）。
///
/// 启动时一次性读进内存，之后读取都是同步的；写入会同时更新内存和磁盘。
class SharedPrefsKeyValueStore implements KeyValueStore {
  SharedPrefsKeyValueStore._(this._prefs);

  final SharedPreferencesWithCache _prefs;

  /// 打开存储。打不开（比如文件损坏）时记下日志，退回到只在内存里的存储，保证 App 能启动。
  static Future<KeyValueStore> open() async {
    try {
      final prefs = await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(),
      );
      return SharedPrefsKeyValueStore._(prefs);
    } on Exception catch (e, s) {
      appLogger('settings').severe('设置存储打不开，这次运行的设置不会被保存', e, s);
      return MemoryKeyValueStore();
    }
  }

  @override
  Object? get(String key) => _prefs.get(key);

  @override
  Future<void> set(String key, Object value) => switch (value) {
    final String v => _prefs.setString(key, v),
    final bool v => _prefs.setBool(key, v),
    final int v => _prefs.setInt(key, v),
    final double v => _prefs.setDouble(key, v),
    final List<String> v => _prefs.setStringList(key, v),
    _ => throw ArgumentError.value(value, 'value', '不支持的类型'),
  };

  @override
  Future<void> remove(String key) => _prefs.remove(key);

  @override
  Set<String> get keys => _prefs.keys;
}

/// 只在内存里的实现：测试用，或者系统存储打不开时兜底。
class MemoryKeyValueStore implements KeyValueStore {
  MemoryKeyValueStore([Map<String, Object>? initial]) : _values = {...?initial};

  final Map<String, Object> _values;

  @override
  Object? get(String key) => _values[key];

  @override
  Future<void> set(String key, Object value) async {
    if (value is! String &&
        value is! bool &&
        value is! int &&
        value is! double &&
        value is! List<String>) {
      throw ArgumentError.value(value, 'value', '不支持的类型');
    }
    _values[key] = value is List<String> ? List<String>.of(value) : value;
  }

  @override
  Future<void> remove(String key) async => _values.remove(key);

  @override
  Set<String> get keys => _values.keys.toSet();
}

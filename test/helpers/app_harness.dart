import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';

/// 测试用的启动配置：内存里的设置、临时数据目录、给定的模块清单。
///
/// 临时目录在测试结束后自动删除。
List<Override> testAppOverrides({
  List<AppModule> modules = const [],
  KeyValueStore? store,
}) {
  final root = Directory.systemTemp.createTempSync('mosaic_test_');
  addTearDown(() => root.deleteSync(recursive: true));
  return [
    keyValueStoreProvider.overrideWithValue(store ?? MemoryKeyValueStore()),
    appPathsProvider.overrideWithValue(AppPaths(root)),
    moduleRegistryProvider.overrideWithValue(ModuleRegistry(modules)),
  ];
}

/// 测试用的 ProviderContainer（测试结束后自动释放）。
ProviderContainer testContainer({
  List<AppModule> modules = const [],
  KeyValueStore? store,
}) {
  final container = ProviderContainer(
    overrides: testAppOverrides(modules: modules, store: store),
  );
  addTearDown(container.dispose);
  return container;
}

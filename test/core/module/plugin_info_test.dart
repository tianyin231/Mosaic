import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/app_info.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/icons/app_icons.dart';

import '../../helpers/fake_module.dart';

/// 什么挂载点都用上的假模块
class _FullModule extends FakeModule {
  _FullModule()
    : super(
        'full',
        widgets: [
          HomeWidgetSpec(
            id: 'a',
            title: '小组件 A',
            builder: (_) => const SizedBox(),
          ),
        ],
        moduleCommands: [
          AppCommand(id: 'go', title: '出发', icon: AppIcons.play, run: (_) {}),
          AppCommand(
            id: 'stop',
            title: '停下',
            icon: AppIcons.pause,
            run: (_) {},
          ),
        ],
        searchFor: (_) async => const [],
      );

  @override
  List<FileHandler> get fileHandlers => [
    FileHandler(
      id: 'full.text',
      label: (_) => '用 full 打开',
      icon: AppIcons.file,
      extensions: const {'txt', 'md'},
      open: (_, _) async {},
    ),
    FileHandler(
      id: 'full.any',
      label: (_) => '用 full 预览',
      icon: AppIcons.file,
      extensions: const {'*', 'md'},
      priority: -1,
      open: (_, _) async {},
    ),
  ];

  @override
  Widget? buildSettingsSection(BuildContext context) => const SizedBox();
}

/// 什么都不提供的假模块（连页面都没有）
class _EmptyModule extends FakeModule {
  _EmptyModule() : super('empty');

  @override
  List<RouteBase> get routes => const [];
}

Future<BuildContext> _context(WidgetTester tester) async {
  late BuildContext context;
  await tester.pumpWidget(
    Builder(
      builder: (c) {
        context = c;
        return const SizedBox();
      },
    ),
  );
  return context;
}

void main() {
  test('模块默认是内置的原生插件：版本是 App 的版本，没有声明权限', () {
    final info = FakeModule('music').pluginInfo;
    expect(info.kind, PluginKind.native);
    expect(info.version, AppInfo.version);
    expect(info.author, isNull);
    expect(info.permissions, isEmpty);
  });

  testWidgets('从各个挂载点自动列出插件提供的功能', (tester) async {
    final features = PluginFeatures.of(_FullModule(), await _context(tester));
    expect(features.page, isTrue);
    expect(features.homeWidgets, ['小组件 A']);
    expect(features.commands, ['出发', '停下']);
    expect(features.search, isTrue);
    // 合并、去重；「什么都能打开」排第一，其余按字母
    expect(features.fileTypes, ['*', 'md', 'txt']);
    expect(features.settings, isTrue);
    expect(features.shellAccessory, isFalse);
    expect(features.isEmpty, isFalse);
  });

  testWidgets('什么都没提供', (tester) async {
    final features = PluginFeatures.of(_EmptyModule(), await _context(tester));
    expect(features.isEmpty, isTrue);
  });

  test('每个权限都写在接口文档的表里', () {
    final doc = File('docs/plugins/permissions.md').readAsStringSync();
    for (final p in PluginPermission.values) {
      expect(doc, contains('| `${p.name}` |'), reason: p.name);
    }
  });
}

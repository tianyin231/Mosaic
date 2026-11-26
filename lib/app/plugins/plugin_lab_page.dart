import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_js/flutter_js.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 插件放在哪（main.dart 里覆盖）
final pluginStoreProvider = Provider<PluginStore>(
  (ref) => throw UnimplementedError('pluginStoreProvider 需要覆盖'),
);

/// 插件实验室（插件验证 spike，开发页面，不翻译）：装示例插件、从文件夹导入、卸载、看加载用时、跑速度测试。
class PluginLabPage extends ConsumerStatefulWidget {
  const PluginLabPage({super.key});

  @override
  ConsumerState<PluginLabPage> createState() => _PluginLabPageState();
}

class _PluginLabPageState extends ConsumerState<PluginLabPage> {
  List<InstalledPlugin> _installed = const [];
  final List<String> _bench = [];

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    final list = await ref.read(pluginStoreProvider).loadAll();
    if (mounted) setState(() => _installed = list);
  }

  void _toast(String m) => AppToast.show(context, m);

  Future<void> _installSamples() async {
    final store = ref.read(pluginStoreProvider);
    for (final s in PluginStore.samples) {
      await store.installSample(s);
    }
    await _reload();
    _toast('装好了 ${PluginStore.samples.length} 个示例插件，重启 App 后生效');
  }

  Future<void> _import() async {
    final uri = await FilePicker.pickDirectory(dialogTitle: '选择插件文件夹');
    if (uri == null) return;
    try {
      final m = await ref
          .read(pluginStoreProvider)
          .importFrom(Directory(uri.toFilePath()));
      await _reload();
      _toast('导入了「${m.name}」，重启 App 后生效');
    } on Object catch (e) {
      _toast('导入失败：$e');
    }
  }

  Future<void> _uninstall(InstalledPlugin p) async {
    await ref.read(pluginStoreProvider).uninstall(p.manifest.id);
    await _reload();
    _toast('卸载了「${p.manifest.name}」，重启 App 后生效');
  }

  /// 速度测试：新建一个 QuickJS，算 fib(25)，再来回调用 1000 次接口
  void _benchmark() {
    final lines = <String>[];
    final sw = Stopwatch()..start();
    final js = getJavascriptRuntime(xhr: false);
    lines.add('启动 QuickJS：${sw.elapsedMilliseconds} ms');
    var calls = 0;
    js.onMessage('ping', (dynamic _) => '${++calls}');
    sw.reset();
    final fib = js.evaluate(
      'function fib(n){return n<2?n:fib(n-1)+fib(n-2)} fib(25)',
    );
    lines.add('fib(25) = ${fib.stringResult}：${sw.elapsedMilliseconds} ms');
    sw.reset();
    js.evaluate("for (var i = 0; i < 1000; i++) sendMessage('ping', '{}');");
    lines.add('JS → Dart 调用 1000 次：${sw.elapsedMilliseconds} ms（实际 $calls 次）');
    sw.reset();
    for (var i = 0; i < 1000; i++) {
      js.evaluate('1+1');
    }
    lines.add('Dart → JS 调用 1000 次：${sw.elapsedMilliseconds} ms');
    js.dispose();
    setState(() {
      _bench
        ..clear()
        ..addAll(lines);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final registry = ref.watch(moduleRegistryProvider);
    final inset = AppLayout.pageInset(t.formFactor);
    final secondary = t.text.callout.copyWith(color: t.colors.textSecondary);
    return SafeArea(
      child: ListView(
        padding: EdgeInsets.all(inset),
        children: [
          const AppPageHeader(
            title: '插件实验室',
            subtitle: '插件验证（spike/plugins）。装好、导入、卸载后要重启 App 才生效',
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AppButton(
                label: '安装示例插件',
                icon: AppIcons.downloadSimple,
                variant: AppButtonVariant.primary,
                onPressed: () => unawaited(_installSamples()),
              ),
              if (PlatformInfo.isDesktop)
                AppButton(
                  label: '从文件夹导入…',
                  icon: AppIcons.folderOpen,
                  onPressed: () => unawaited(_import()),
                ),
              AppButton(
                label: '速度测试',
                icon: AppIcons.waveform,
                onPressed: _benchmark,
              ),
            ],
          ),
          if (_bench.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(_bench.join('\n'), style: secondary),
          ],
          const SizedBox(height: AppSpacing.lg),
          SettingsGroup(
            title: '已安装（${_installed.length}）',
            children: [for (final p in _installed) _row(p, registry)],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '插件文件夹：${ref.read(pluginStoreProvider).root.path}',
            style: secondary,
          ),
        ],
      ),
    );
  }

  Widget _row(InstalledPlugin p, ModuleRegistry registry) {
    final m = p.manifest;
    final module = registry.byId(m.id);
    final inst = module is PluginModule ? module.instance : null;
    final status = module is! PluginModule
        ? '重启后生效'
        : inst == null
        ? '还没用过（用到时才加载）'
        : '界面解析 ${inst.metrics.uiParseMs} ms · 脚本启动 ${inst.metrics.jsStartMs} ms'
              ' · 事件 ${inst.metrics.events} 次，上次 ${inst.metrics.lastEventMs} ms'
              '${inst.errors.value.isEmpty ? '' : ' · ${inst.errors.value.length} 个错误'}';
    return SettingsRow(
      label: '${m.name}  ${m.version}',
      description:
          '${m.id} · 权限：${m.permissions.isEmpty ? '无' : m.permissions.join('、')}\n$status',
      trailing: AppIconButton(
        icon: AppIcons.trash,
        tooltip: '卸载',
        onPressed: () => unawaited(_uninstall(p)),
      ),
    );
  }
}

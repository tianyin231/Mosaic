import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/engine/js_engine.dart';
import 'package:mosaic/app/plugins/installed_plugins.dart';
import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 插件实验室（开发页面，不翻译）：装示例插件、从文件夹导入、卸载、试卡死保护、测速。
/// 给用户用的安装管理在 P4-3（插件管理页）
class PluginLabPage extends ConsumerStatefulWidget {
  const PluginLabPage({super.key});

  @override
  ConsumerState<PluginLabPage> createState() => _PluginLabPageState();
}

class _PluginLabPageState extends ConsumerState<PluginLabPage> {
  static const _samples = ['counter', 'weather', 'quote'];

  /// 试卡死保护：四个按钮四种出事的办法
  static const _trouble = {
    PluginPackage.manifestFile:
        '{"api":1,"id":"trouble","name":"捣乱","version":"0.1.0","icon":"warning",'
        '"description":"试卡死保护用的","page":true,'
        '"homeWidget":{"title":"捣乱"}}',
    PluginPackage.uiFile:
        'import core; import mosaic;\n'
        'widget Page = PageFrame(title: "捣乱", child: Buttons());\n'
        'widget HomeWidget = Buttons();\n'
        'widget Buttons = Wrap(spacing: 8.0, runSpacing: 8.0, children: [\n'
        '  Label(text: ["还活着：", data.n]),\n'
        '  Button(label: "加一", onPressed: event "add" {}),\n'
        '  Button(label: "死循环", onPressed: event "loop" {}),\n'
        '  Button(label: "吃内存", onPressed: event "memory" {}),\n'
        '  Button(label: "无限递归", onPressed: event "recurse" {}),\n'
        '  Button(label: "写错了", onPressed: event "error" {}),\n'
        ']);',
    PluginPackage.scriptFile:
        'let n = 0;\n'
        'mosaic.setState({ n });\n'
        'mosaic.on("add", () => mosaic.setState({ n: ++n }));\n'
        'mosaic.on("loop", () => { while (true) {} });\n'
        'mosaic.on("memory", () => { const a = []; while (true) a.push(new Array(1000).fill(1)); });\n'
        'mosaic.on("recurse", () => { const f = () => f(); f(); });\n'
        'mosaic.on("error", () => { notDefined(); });\n',
  };

  List<String> _bench = const [];

  PluginInstaller get _installer => ref.read(pluginInstallerProvider);

  void _toast(String m) {
    if (mounted) AppToast.show(context, m);
  }

  Future<void> _install(Future<PluginPackage> Function() read) async {
    try {
      final package = await read();
      await _installer.install(package);
      _toast('装好了「${package.manifest.name}」：${_where(package.manifest)}');
    } on Object catch (e) {
      _toast('没装上：$e');
    }
  }

  /// 装好以后在哪里能看到（没有页面的插件不在侧栏里，容易以为没装上）
  static String _where(PluginManifest m) => [
    if (m.page) '侧栏',
    if (m.homeWidget != null) '首页小组件',
    if (m.commands.isNotEmpty) '命令面板',
  ].join('、');

  Future<void> _installSamples() async {
    final l10n = context.l10n;
    for (final id in _samples) {
      await _install(
        () async => PluginPackage.parse({
          for (final f in PluginPackage.fileNames)
            f: await rootBundle.loadString('assets/plugins/$id/$f'),
        }, l10n),
      );
    }
  }

  Future<void> _import() async {
    final l10n = context.l10n;
    final uri = await FilePicker.pickDirectory(dialogTitle: '选择插件文件夹');
    if (uri == null) return;
    await _install(
      () => PluginPackage.fromDirectory(Directory(uri.toFilePath()), l10n),
    );
  }

  Future<void> _uninstall(PluginModule m) async {
    await _installer.uninstall(m.id);
    _toast('卸载了「${m.manifest.name}」');
  }

  /// 速度测试：新建一个引擎，算 fib(25)，再来回调用 1000 次
  void _benchmark() {
    final lines = <String>[];
    final sw = Stopwatch()..start();
    var calls = 0;
    final js = ref.read(jsEngineFactoryProvider)(
      onMessage: (_) => '${++calls}',
      onFailure: (_) {},
      onConsole: (_) {},
    );
    void lap(String what) {
      lines.add('$what：${sw.elapsedMilliseconds} ms');
      sw.reset();
    }

    try {
      lap('启动引擎');
      js.run('function f(n){return n<2?n:f(n-1)+f(n-2)} f(25)', source: 'b');
      lap('fib(25)');
      js.run('for (let i=0;i<1000;i++) __mosaicSend("x")', source: 'b');
      lap('脚本 → App 1000 次（实际 $calls 次）');
      for (var i = 0; i < 1000; i++) {
        js.run('1+1', source: 'b');
      }
      lap('App → 脚本 1000 次');
      try {
        js.run('while(true){}', source: 'b');
        lines.add('死循环：没有拦住');
      } on JsFailure catch (e) {
        lap('死循环被拦住（${e.kind.name}）');
      }
    } on Object catch (e) {
      lines.add('出错：$e');
    } finally {
      js.dispose();
    }
    setState(() => _bench = lines);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final plugins = ref.watch(installedPluginsProvider);
    final l10n = context.l10n;
    final secondary = t.text.callout.copyWith(color: t.colors.textSecondary);
    return ColoredBox(
      color: t.colors.bgBase,
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(AppLayout.pageInset(t.formFactor)),
          children: [
            const AppPageHeader(title: '插件实验室', subtitle: '装好、卸载马上生效，不用重启'),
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
                  label: '安装「捣乱」（试卡死保护）',
                  icon: AppIcons.warning,
                  onPressed: () => unawaited(
                    _install(() async => PluginPackage.parse(_trouble, l10n)),
                  ),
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
              title: '已安装（${plugins.length}）',
              children: [for (final p in plugins) _row(p)],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '插件文件夹：${ref.read(pluginStoreProvider).root.path}',
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(PluginModule p) {
    final status = p.instance?.status.value;
    return SettingsRow(
      label: '${p.manifest.name}  ${p.manifest.version}',
      description:
          '${p.id} · ${_where(p.manifest)}\n${status == null ? '还没用过（用到时才加载）' : status.stopped ?? '正在运行，${status.problems.length} 个错误'}',
      trailing: AppIconButton(
        icon: AppIcons.trash,
        tooltip: '卸载',
        onPressed: () => unawaited(_uninstall(p)),
      ),
    );
  }
}

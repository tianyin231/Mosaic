// P3-1 技术验证页（只在分支 spike/p3-1 上，不合并）。
// 验证：安卓「所有文件访问权限」+ 按路径浏览、PDF（pdfrx）、代码高亮（re_highlight 对比 val_highlight）、
// Markdown（flutter_markdown_plus）、图片。界面文字直接写在这里（验证页不进文案文件）。
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:permission_handler/permission_handler.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/modules/files/spike/files_spike_preview.dart';

class FilesSpikePage extends StatefulWidget {
  const FilesSpikePage({super.key});

  @override
  State<FilesSpikePage> createState() => _FilesSpikePageState();
}

class _FilesSpikePageState extends State<FilesSpikePage> {
  String? _path;
  List<FileSystemEntity> _entries = const [];
  String _status = '';
  String _permission = '';

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    if (Platform.isAndroid) {
      final s = await Permission.manageExternalStorage.status;
      setState(() => _permission = '所有文件访问权限：${s.name}');
      await _open('/storage/emulated/0');
    } else {
      await _open(
        Platform.environment['USERPROFILE'] ??
            Platform.environment['HOME'] ??
            Directory.current.path,
      );
    }
  }

  Future<void> _requestPermission() async {
    final s = await Permission.manageExternalStorage.request();
    if (!mounted) return;
    setState(() => _permission = '所有文件访问权限：${s.name}');
    if (_path != null) await _open(_path!);
  }

  Future<void> _pickFolder() async {
    final uri = await FilePicker.pickDirectory(dialogTitle: '选一个文件夹');
    if (uri == null) return;
    await _open(uri.toFilePath(windows: Platform.isWindows));
  }

  Future<void> _open(String path) async {
    final watch = Stopwatch()..start();
    try {
      final list = await Directory(path).list(followLinks: false).toList();
      list.sort((a, b) {
        final da = a is Directory, db = b is Directory;
        if (da != db) return da ? -1 : 1;
        return _name(a).toLowerCase().compareTo(_name(b).toLowerCase());
      });
      if (!mounted) return;
      setState(() {
        _path = path;
        _entries = list;
        _status = '${list.length} 项，列目录用了 ${watch.elapsedMilliseconds} ms';
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _path = path;
        _entries = const [];
        _status = '打不开：$e';
      });
    }
  }

  static String _name(FileSystemEntity e) =>
      e.path.substring(e.path.lastIndexOf(Platform.pathSeparator) + 1);

  void _up() {
    final p = _path;
    if (p == null) return;
    final parent = Directory(p).parent.path;
    if (parent != p) unawaited(_open(parent));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('P3-1 文件验证页', style: t.text.title),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (Platform.isAndroid)
                  AppButton(
                    label: '申请所有文件访问权限',
                    variant: AppButtonVariant.primary,
                    onPressed: () => unawaited(_requestPermission()),
                  )
                else
                  AppButton(
                    label: '选文件夹',
                    onPressed: () => unawaited(_pickFolder()),
                  ),
                AppButton(label: '上一级', onPressed: _up),
                AppButton(
                  label: '代码高亮速度测试',
                  onPressed: () => unawaited(
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HighlightBenchmarkPage(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_permission.isNotEmpty)
              Text(_permission, style: t.text.callout),
            Text(
              _path ?? '',
              style: t.text.callout.copyWith(color: t.colors.textSecondary),
            ),
            Text(
              _status,
              style: t.text.caption.copyWith(color: t.colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView.builder(
                itemCount: _entries.length,
                itemBuilder: (context, i) {
                  final e = _entries[i];
                  final dir = e is Directory;
                  return AppListTile(
                    icon: dir ? AppIcons.folderSimple : AppIcons.file,
                    title: _name(e),
                    subtitle: dir ? null : _size(e),
                    onTap: () => dir
                        ? unawaited(_open(e.path))
                        : unawaited(
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    SpikePreviewPage(file: File(e.path)),
                              ),
                            ),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _size(FileSystemEntity e) {
    try {
      final n = (e as File).lengthSync();
      if (n < 1024) return '$n B';
      if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
      return '${(n / 1024 / 1024).toStringAsFixed(1)} MB';
    } on Object {
      return '';
    }
  }
}

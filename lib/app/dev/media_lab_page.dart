import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';

final _log = appLogger('dev.media');

/// 媒体引擎测试页（开发用，P2-3）：不经过音乐模块，直接检查 `core/services/media`。
///
/// 只在调试版里登记（main.dart → devToolsProvider），从设置「关于」里打开。
/// 开发页面的文字不进 ARB（CONVENTIONS 第 10 节）。
class MediaLabPage extends ConsumerStatefulWidget {
  const MediaLabPage({super.key});

  @override
  ConsumerState<MediaLabPage> createState() => _MediaLabPageState();
}

class _MediaLabPageState extends ConsumerState<MediaLabPage> {
  MediaPlayer? _player;
  late final MediaSession _session;
  final List<StreamSubscription<Object?>> _subs = [];

  List<String> _paths = const [];
  int _index = -1;
  bool _playing = false;
  bool _buffering = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double? _dragging;
  double _volume = 1;
  String? _error;
  String? _lastCommand;
  int? _openMs;
  Stopwatch? _openWatch;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _session = ref.read(mediaSessionProvider);
    try {
      final p = ref.read(mediaPlayerFactoryProvider)();
      _player = p;
      _volume = p.volume;
      _subs
        ..add(
          p.playing.listen((v) {
            if (v && _openWatch != null) {
              _openMs = _openWatch!.elapsedMilliseconds;
              _openWatch = null;
            }
            setState(() => _playing = v);
            _syncSession();
          }),
        )
        ..add(p.position.listen((v) => setState(() => _position = v)))
        ..add(p.duration.listen((v) => setState(() => _duration = v)))
        ..add(p.buffering.listen((v) => setState(() => _buffering = v)))
        ..add(p.completed.listen((_) => unawaited(_skip(1))))
        ..add(
          p.errors.listen((e) {
            _log.warning('播放出错：$e');
            setState(() => _error = e);
          }),
        );
    } on Object catch (e, s) {
      _log.severe('创建播放器失败', e, s);
      _error = '创建播放器失败：$e';
    }
    _subs.add(_session.commands.listen(_onCommand));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_player?.dispose());
    _session.clear();
    super.dispose();
  }

  String _name(String path) {
    final base = path.split(RegExp(r'[\\/]')).last;
    final dot = base.lastIndexOf('.');
    return dot > 0 ? base.substring(0, dot) : base;
  }

  void _onCommand(MediaCommand c) {
    setState(() => _lastCommand = c.runtimeType.toString());
    final p = _player;
    if (p == null) return;
    switch (c) {
      case MediaPlay():
        unawaited(p.play());
      case MediaPause():
        unawaited(p.pause());
      case MediaSkipNext():
        unawaited(_skip(1));
      case MediaSkipPrevious():
        unawaited(_skip(-1));
      case MediaSeek(:final position):
        unawaited(_seek(position));
      case MediaStop():
        unawaited(p.pause());
        _session.clear();
    }
  }

  void _syncSession() {
    _session.update(
      playing: _playing,
      position: _player?.currentPosition ?? Duration.zero,
      canSkipPrevious: _paths.length > 1,
      canSkipNext: _paths.length > 1,
    );
  }

  Future<void> _pick() async {
    setState(() => _picking = true);
    try {
      final files = await FilePicker.pickFiles(type: FileType.audio);
      if (files.isEmpty) return;
      final tmp = await getTemporaryDirectory();
      final paths = <String>[];
      for (final f in files) {
        var path = f.path;
        // 安卓上有时拿不到真实路径，先拷到临时目录（音乐模块会用文件夹 + 权限的办法，见 music.md）
        if (path == null) {
          final copy = File('${tmp.path}${Platform.pathSeparator}${f.name}');
          await copy.writeAsBytes(await f.readAsBytes(), flush: true);
          path = copy.path;
        }
        paths.add(path);
      }
      setState(() => _paths = paths);
      await _openAt(0);
    } on Object catch (e, s) {
      _log.warning('选文件失败', e, s);
      setState(() => _error = '选文件失败：$e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _openAt(int i) async {
    final p = _player;
    if (p == null || i < 0 || i >= _paths.length) return;
    final path = _paths[i];
    setState(() {
      _index = i;
      _error = null;
      _openMs = null;
      _position = Duration.zero;
    });
    _session.show(
      MediaInfo(id: path, title: _name(path), artist: 'Mosaic 媒体引擎测试'),
    );
    _openWatch = Stopwatch()..start();
    try {
      await p.open(path);
    } on Object catch (e, s) {
      _log.warning('打开失败', e, s);
      setState(() => _error = '打开失败：$e');
    }
    _syncSession();
  }

  Future<void> _skip(int delta) async {
    if (_paths.isEmpty) return;
    await _openAt((_index + delta + _paths.length) % _paths.length);
  }

  Future<void> _seek(Duration to) async {
    await _player?.seek(to);
    _position = to;
    _syncSession();
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = _player;
    final hasTrack = p != null && _index >= 0;
    final maxSec = _duration.inMilliseconds / 1000;
    final posSec = (_dragging ?? _position.inMilliseconds / 1000).clamp(
      0.0,
      maxSec > 0 ? maxSec : 1.0,
    );
    final numbers = t.text.callout.copyWith(
      color: t.colors.textSecondary,
      fontFeatures: AppTypography.tabularFigures,
    );
    Widget value(String text) => Text(text, style: numbers);

    return SafeArea(
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: AppLayout.pageInset(t.formFactor),
          vertical: AppSpacing.xl,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.readableMaxWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppPageHeader(
                    title: '媒体引擎',
                    subtitle:
                        'P2-3：直接检查播放引擎和系统媒体控制。选几个音频文件，试试播放、拖进度、切到后台、'
                        '通知栏 / 锁屏 / 媒体卡片和键盘媒体键。',
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SettingsGroup(
                    title: '文件',
                    children: [
                      SettingsRow(
                        label: _paths.isEmpty
                            ? '还没有选文件'
                            : '${_paths.length} 个文件',
                        description: '可以一次选多个',
                        trailing: AppButton(
                          label: _picking ? '正在打开…' : '选择音频文件',
                          icon: AppIcons.folderOpen,
                          onPressed: _picking || p == null ? null : _pick,
                        ),
                      ),
                      for (final (i, path) in _paths.indexed)
                        SettingsRow(
                          label: _name(path),
                          description: i == _index ? '正在播放' : null,
                          onTap: () => unawaited(_openAt(i)),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SettingsGroup(
                    title: '播放',
                    children: [
                      SettingsRow(
                        label: hasTrack ? _name(_paths[_index]) : '没有在放',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIconButton(
                              icon: AppIcons.skipBackFill,
                              tooltip: '上一首',
                              onPressed: hasTrack
                                  ? () => unawaited(_skip(-1))
                                  : null,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            AppIconButton(
                              icon: _playing
                                  ? AppIcons.pauseFill
                                  : AppIcons.playFill,
                              tooltip: _playing ? '暂停' : '播放',
                              onPressed: hasTrack
                                  ? () => unawaited(
                                      _playing ? p.pause() : p.play(),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            AppIconButton(
                              icon: AppIcons.skipForwardFill,
                              tooltip: '下一首',
                              onPressed: hasTrack
                                  ? () => unawaited(_skip(1))
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      SettingsSliderRow(
                        label: '进度',
                        hint: '${_fmt(_position)} / ${_fmt(_duration)}',
                        value: posSec,
                        min: 0,
                        max: maxSec > 0 ? maxSec : 1,
                        format: (v) =>
                            _fmt(Duration(milliseconds: (v * 1000).round())),
                        enabled: hasTrack && maxSec > 0,
                        onPreview: (v) => setState(() => _dragging = v),
                        onCommit: (v) {
                          setState(() => _dragging = null);
                          unawaited(
                            _seek(Duration(milliseconds: (v * 1000).round())),
                          );
                        },
                      ),
                      SettingsSliderRow(
                        label: '音量',
                        value: _volume * 100,
                        min: 0,
                        max: 100,
                        step: 1,
                        format: (v) => '${v.round()}%',
                        enabled: p != null,
                        onPreview: (v) {
                          setState(() => _volume = v / 100);
                          unawaited(p?.setVolume(v / 100));
                        },
                        onCommit: (v) => unawaited(p?.setVolume(v / 100)),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SettingsGroup(
                    title: '状态',
                    children: [
                      SettingsRow(
                        label: '播放中',
                        trailing: value(_playing ? '是' : '否'),
                      ),
                      SettingsRow(
                        label: '缓冲中',
                        trailing: value(_buffering ? '是' : '否'),
                      ),
                      SettingsRow(
                        label: '打开到出声',
                        description: '从「打开文件」到开始播放用了多久',
                        trailing: value(_openMs == null ? '—' : '$_openMs ms'),
                      ),
                      SettingsRow(
                        label: '最近一次系统操作',
                        description: '通知栏、锁屏、媒体卡片、媒体键按下时会变',
                        trailing: value(_lastCommand ?? '—'),
                      ),
                      SettingsRow(label: '出错', description: _error ?? '没有'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// P2-1 技术验证（spike）专用，只在 spike/p2-1 分支上，不合并进 main。
// 文字直接写在这里，不进 ARB（这个页面不会合并）。
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/slider.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/modules/demo/spike/spike_audio_handler.dart';
import 'package:mosaic/modules/demo/spike/spike_engines.dart';
import 'package:mosaic/modules/demo/spike/spike_metadata.dart';
import 'package:mosaic/modules/demo/ui/widgets/demo_page_frame.dart';

/// 音频技术验证：选几个音乐文件，用 media_kit / just_audio 播放，看标签和封面读得对不对
class AudioSpikePage extends StatefulWidget {
  const AudioSpikePage({super.key});

  @override
  State<AudioSpikePage> createState() => _AudioSpikePageState();
}

class _AudioSpikePageState extends State<AudioSpikePage> {
  SpikeAudioHandler? get _h => SpikeAudio.handler;
  bool _picking = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  double? _dragging;
  final List<StreamSubscription<Object?>> _subs = [];

  @override
  void initState() {
    super.initState();
    final h = _h;
    if (h == null) return;
    _subs
      ..add(h.position.listen((p) => setState(() => _pos = p)))
      ..add(h.duration.listen((d) => setState(() => _dur = d)))
      ..add(h.playbackState.listen((_) => setState(() {})))
      ..add(h.mediaItem.listen((_) => setState(() {})));
    h.lastError.addListener(_refresh);
    h.openMs.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _h?.lastError.removeListener(_refresh);
    _h?.openMs.removeListener(_refresh);
    super.dispose();
  }

  /// 选文件。安卓上拿到的可能不是本地路径，先拷到临时目录
  Future<void> _pick() async {
    final h = _h;
    if (h == null) return;
    setState(() => _picking = true);
    try {
      final files = await FilePicker.pickFiles(type: FileType.audio);
      if (files.isEmpty) return;
      final tmp = await getTemporaryDirectory();
      final paths = <String>[];
      for (final f in files) {
        var path = f.path;
        if (path == null) {
          final copy = File('${tmp.path}${Platform.pathSeparator}${f.name}');
          await copy.writeAsBytes(await f.readAsBytes(), flush: true);
          path = copy.path;
        }
        paths.add(path);
      }
      final tags = await Future.wait(paths.map(readSpikeTags));
      await h.setTracks(tags, 0);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final h = _h;
    if (h == null) {
      return DemoPageFrame(
        children: [
          const AppPageHeader(title: '音频技术验证（P2-1）'),
          Text('播放器没初始化好：${SpikeAudio.initError ?? '未知原因'}'),
        ],
      );
    }
    return DemoPageFrame(
      children: [
        const AppPageHeader(
          title: '音频技术验证（P2-1）',
          subtitle: '选几个音乐文件，分别用两个引擎播放，对比效果',
        ),
        _controls(context, h),
        if (h.current != null) _nowPlaying(context, h),
        if (h.tracks.isNotEmpty) _trackList(context, h),
      ],
    );
  }

  Widget _controls(BuildContext context, SpikeAudioHandler h) => SettingsGroup(
    title: '引擎和文件',
    children: [
      SettingsRow(
        label: '播放引擎',
        description: '切换后从当前位置接着放',
        trailing: SegmentedControl<SpikeEngineKind>(
          segments: const [
            AppSegment(value: SpikeEngineKind.mediaKit, label: 'media_kit'),
            AppSegment(value: SpikeEngineKind.justAudio, label: 'just_audio'),
          ],
          selected: h.kind,
          onChanged: (k) async {
            await h.useEngine(k);
            if (mounted) setState(() {});
          },
        ),
      ),
      SettingsRow(
        label: '音乐文件',
        description: '可以一次选多个（mp3、flac、m4a、wav、ogg 各一个最好）',
        trailing: AppButton(
          label: _picking ? '读取中…' : '选择文件',
          icon: AppIcons.musicNotes,
          variant: AppButtonVariant.primary,
          onPressed: _picking ? null : _pick,
        ),
      ),
    ],
  );

  Widget _nowPlaying(BuildContext context, SpikeAudioHandler h) {
    final t = context.tokens;
    final tags = h.current!;
    final playing = h.playbackState.value.playing;
    final total = _dur > Duration.zero
        ? _dur
        : (tags.duration ?? Duration.zero);
    final maxMs = total.inMilliseconds
        .toDouble()
        .clamp(1.0, double.infinity)
        .toDouble();
    final value = (_dragging ?? _pos.inMilliseconds.toDouble())
        .clamp(0.0, maxMs)
        .toDouble();
    return SettingsGroup(
      title: '正在播放',
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(t.radii.md),
                child: SizedBox.square(
                  dimension: 96,
                  child: tags.cover == null
                      ? ColoredBox(
                          color: t.colors.fill,
                          child: Icon(
                            AppIcons.musicNotes,
                            color: t.colors.textTertiary,
                          ),
                        )
                      : Image.memory(
                          tags.cover!,
                          fit: BoxFit.cover,
                          cacheWidth: 192,
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h.mediaItem.value?.title ?? '',
                      style: t.text.headline,
                    ),
                    Text(
                      [tags.artist, tags.album].whereType<String>().join(' · '),
                      style: t.text.callout.copyWith(
                        color: t.colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '引擎：${h.kind.name}　开始播放用时：${h.openMs.value == null ? '…' : '${h.openMs.value} ms'}',
                      style: t.text.caption,
                    ),
                    if (h.lastError.value != null)
                      Text(
                        '出错：${h.lastError.value}',
                        style: t.text.caption.copyWith(color: t.colors.danger),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              Text(
                _fmt(Duration(milliseconds: value.round())),
                style: t.text.caption,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppSlider(
                  value: value,
                  max: maxMs,
                  semanticLabel: '进度',
                  onChanged: (v) => setState(() => _dragging = v),
                  onChangeEnd: (v) async {
                    await h.seek(Duration(milliseconds: v.round()));
                    if (mounted) setState(() => _dragging = null);
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(_fmt(total), style: t.text.caption),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIconButton(
                icon: AppIcons.skipBack,
                tooltip: '上一首',
                onPressed: h.skipToPrevious,
              ),
              const SizedBox(width: AppSpacing.lg),
              AppIconButton(
                icon: playing ? AppIcons.pause : AppIcons.play,
                tooltip: playing ? '暂停' : '播放',
                onPressed: playing ? h.pause : h.play,
              ),
              const SizedBox(width: AppSpacing.lg),
              AppIconButton(
                icon: AppIcons.skipForward,
                tooltip: '下一首',
                onPressed: h.skipToNext,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _trackList(BuildContext context, SpikeAudioHandler h) => SettingsGroup(
    title: '读到的标签（后台读取，含封面）',
    children: [
      for (final (i, tags) in h.tracks.indexed)
        SettingsRow(
          label:
              '${i == h.index ? '▶ ' : ''}${tags.title ?? tags.path.split(Platform.pathSeparator).last}',
          description: tags.error != null
              ? '读标签出错：${tags.error}'
              : [
                  '艺人：${tags.artist ?? '—'}',
                  '专辑：${tags.album ?? '—'}',
                  '时长：${tags.duration == null ? '—' : _fmt(tags.duration!)}',
                  if (tags.bitrate != null) '码率 ${tags.bitrate}',
                  if (tags.sampleRate != null) '${tags.sampleRate} Hz',
                  '封面：${tags.cover == null ? '无' : '有'}',
                  '内嵌歌词：${tags.hasLyrics ? '有' : '无'}',
                  '读取 ${tags.readMs} ms',
                ].join('　'),
          onTap: () => h.playAt(i),
        ),
    ],
  );
}

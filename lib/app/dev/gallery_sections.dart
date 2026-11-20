import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/dev/gallery_page.dart';
import 'package:mosaic/design/components/app_shape.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 组件预览页的各个区块（演示用的数据都是假的）。
class GallerySections extends StatefulWidget {
  const GallerySections({super.key});

  @override
  State<GallerySections> createState() => _GallerySectionsState();
}

class _GallerySectionsState extends State<GallerySections> {
  bool _playing = true;
  bool _shuffle = false;
  bool _liked = true;
  int _selectedTrack = 0;
  bool _music = true;
  bool _video = false;
  String _browse = '歌曲';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(title: '按钮', child: _buttons()),
        GallerySection(title: '图标按钮', child: _iconButtons()),
        GallerySection(title: '列表', child: _list()),
        GallerySection(title: '开关和分段控件', child: _toggles()),
        GallerySection(title: '输入框', child: _fields()),
        const GallerySection(title: '毛玻璃', child: _GlassDemo()),
        GallerySection(title: '弹出层', child: _popups()),
      ],
    );
  }

  Widget _buttons() => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      AppButton(
        label: '随机播放',
        icon: AppIcons.shuffle,
        variant: AppButtonVariant.primary,
        onPressed: () {},
      ),
      AppButton(label: '播放全部', icon: AppIcons.play, onPressed: () {}),
      AppButton(
        label: '了解更多',
        variant: AppButtonVariant.plain,
        onPressed: () {},
      ),
      AppButton(
        label: '删除',
        icon: AppIcons.trash,
        variant: AppButtonVariant.destructive,
        onPressed: () {},
      ),
      const AppButton(
        label: '已禁用',
        variant: AppButtonVariant.primary,
        onPressed: null,
      ),
    ],
  );

  Widget _iconButtons() => Wrap(
    spacing: AppSpacing.xs,
    runSpacing: AppSpacing.xs,
    children: [
      AppIconButton(
        icon: AppIcons.shuffle,
        tooltip: '随机播放',
        selected: _shuffle,
        onPressed: () => setState(() => _shuffle = !_shuffle),
      ),
      AppIconButton(
        icon: AppIcons.skipBackFill,
        tooltip: '上一首',
        onPressed: () {},
      ),
      AppIconButton(
        icon: _playing ? AppIcons.pauseFill : AppIcons.playFill,
        tooltip: _playing ? '暂停' : '播放',
        onPressed: () => setState(() => _playing = !_playing),
      ),
      AppIconButton(
        icon: AppIcons.skipForwardFill,
        tooltip: '下一首',
        onPressed: () {},
      ),
      AppIconButton(
        icon: AppIcons.heart,
        selectedIcon: AppIcons.heartFill,
        tooltip: '收藏',
        selected: _liked,
        onPressed: () => setState(() => _liked = !_liked),
      ),
      const AppIconButton(
        icon: AppIcons.shareNetwork,
        tooltip: '分享（已禁用）',
        onPressed: null,
      ),
    ],
  );

  Widget _list() {
    const tracks = [('晴天', '周杰伦 · 叶惠美'), ('夜曲', '周杰伦 · 十一月的萧邦')];
    return Column(
      children: [
        for (var i = 0; i < tracks.length; i++)
          AppListTile(
            title: tracks[i].$1,
            subtitle: tracks[i].$2,
            icon: AppIcons.musicNotes,
            selected: _selectedTrack == i,
            trailing: const Text('4:29'),
            onTap: () => setState(() => _selectedTrack = i),
          ),
        AppListTile(
          title: '文档',
          icon: AppIcons.folderSimple,
          trailing: const Icon(AppIcons.caretRight),
          onTap: () {},
        ),
        const AppListTile(
          title: '已禁用的一行',
          icon: AppIcons.lockSimple,
          enabled: false,
        ),
      ],
    );
  }

  Widget _toggles() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppListTile(
        title: '音乐',
        subtitle: '本地音乐播放器',
        icon: AppIcons.musicNotes,
        trailing: AppSwitch(
          value: _music,
          semanticLabel: '音乐模块',
          onChanged: (v) => setState(() => _music = v),
        ),
      ),
      AppListTile(
        title: '视频',
        subtitle: '本地视频播放器',
        icon: AppIcons.filmStrip,
        trailing: AppSwitch(
          value: _video,
          semanticLabel: '视频模块',
          onChanged: (v) => setState(() => _video = v),
        ),
      ),
      const AppListTile(
        title: '2FA 验证器（已禁用）',
        icon: AppIcons.shieldCheck,
        trailing: AppSwitch(value: true, onChanged: null),
      ),
      const SizedBox(height: AppSpacing.md),
      SegmentedControl<String>(
        segments: const [
          AppSegment(value: '歌曲', label: '歌曲'),
          AppSegment(value: '专辑', label: '专辑'),
          AppSegment(value: '艺人', label: '艺人'),
          AppSegment(value: '文件夹', label: '文件夹'),
        ],
        selected: _browse,
        onChanged: (v) => setState(() => _browse = v),
      ),
    ],
  );

  Widget _fields() => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppTextField(
        placeholder: '搜索歌曲、文件或命令',
        icon: AppIcons.magnifyingGlass,
        clearable: true,
      ),
      SizedBox(height: AppSpacing.md),
      AppTextField(
        placeholder: '口令',
        icon: AppIcons.lockSimple,
        obscureText: true,
      ),
      SizedBox(height: AppSpacing.md),
      AppTextField(placeholder: '已禁用', enabled: false),
    ],
  );

  Widget _popups() {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            AppButton(label: '打开 Sheet', onPressed: _openSheet),
            AppButton(
              label: '显示轻提示',
              onPressed: () =>
                  AppToast.show(context, '已复制到剪贴板', icon: AppIcons.checkCircle),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppContextMenu(
          entries: [
            AppMenuItem(
              label: '复制',
              icon: AppIcons.copy,
              shortcut: 'Ctrl C',
              onSelected: () => AppToast.show(context, '选了「复制」'),
            ),
            AppMenuItem(
              label: '重命名',
              icon: AppIcons.pencilSimple,
              onSelected: () => AppToast.show(context, '选了「重命名」'),
            ),
            AppMenuItem(label: '移动（已禁用）', enabled: false, onSelected: () {}),
            const AppMenuDivider(),
            AppMenuItem(
              label: '删除',
              icon: AppIcons.trash,
              destructive: true,
              onSelected: () => AppToast.show(context, '选了「删除」'),
            ),
          ],
          child: AppSurface(
            radius: t.radii.md,
            color: t.colors.fill,
            child: SizedBox(
              height: AppSpacing.xxxl * 2,
              child: Center(
                child: Text(
                  '在这里点右键（手机上长按）',
                  style: t.text.callout.copyWith(color: t.colors.textSecondary),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openSheet() async {
    final result = await showAppSheet<bool>(
      context,
      builder: (context) {
        final t = context.tokens;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('新建歌单', style: t.text.title),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '手机上可以往下拖关闭；电脑上点外面或按 Esc 关闭。',
              style: t.text.callout.copyWith(color: t.colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppTextField(placeholder: '歌单名称', autofocus: true),
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton(
                  label: '取消',
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppButton(
                  label: '创建',
                  variant: AppButtonVariant.primary,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (!mounted || result != true) return;
    AppToast.show(context, '歌单已创建', icon: AppIcons.checkCircle);
  }
}

/// 毛玻璃演示：彩色背景上叠两块玻璃，调「浮层毛玻璃」能看到变化。
class _GlassDemo extends StatelessWidget {
  const _GlassDemo();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppShape.clip(
      radius: t.radii.md,
      child: SizedBox(
        height: AppSpacing.xxxl * 4,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AccentPreset.blue.color,
                      AccentPreset.purple.color,
                      AccentPreset.pink.color,
                      AccentPreset.orange.color,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: AppSpacing.lg,
              top: AppSpacing.md,
              child: Text(
                'Mosaic',
                style: t.text.largeTitle.copyWith(color: t.colors.knob),
              ),
            ),
            Positioned(
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              bottom: AppSpacing.lg,
              child: Center(
                child: GlassPanel(
                  kind: GlassKind.bar,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIconButton(
                        icon: AppIcons.houseFill,
                        tooltip: '首页',
                        selected: true,
                        onPressed: () {},
                      ),
                      AppIconButton(
                        icon: AppIcons.musicNotes,
                        tooltip: '音乐',
                        onPressed: () {},
                      ),
                      AppIconButton(
                        icon: AppIcons.folderSimple,
                        tooltip: '文件',
                        onPressed: () {},
                      ),
                      AppIconButton(
                        icon: AppIcons.gearSix,
                        tooltip: '设置',
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

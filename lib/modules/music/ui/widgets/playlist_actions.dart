import 'dart:async';

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 收藏和歌单的操作（P2-12）：收藏 / 取消、新建、改名、删除、加到歌单。
///
/// 轻提示用最外层导航栈的 context：点的那一行、那个页面在数据库写完后可能已经不在了
/// （比如删掉的歌单，页面马上变成「找不到」）。
BuildContext _stable(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).context;

/// 收藏或取消收藏这首歌。[toast] 为 true 时提示一下（从菜单里点的；爱心按钮自己会变，不用提示）
Future<void> toggleFavorite(
  BuildContext context,
  WidgetRef ref,
  String trackKey, {
  bool toast = false,
}) async {
  final favorite = !ref.read(favoriteKeysProvider).contains(trackKey);
  final l10n = context.l10n;
  final toastAt = _stable(context);
  await ref
      .read(playlistStoreProvider)
      .setFavorite(trackKey, favorite: favorite);
  if (!toast || !toastAt.mounted) return;
  AppToast.show(
    toastAt,
    favorite ? l10n.music_favorited : l10n.music_unfavorited,
    icon: favorite ? AppIcons.heartFill : AppIcons.heart,
  );
}

/// 新建歌单（可以带上歌），成功后提示。取消了返回 null
Future<String?> createPlaylist(
  BuildContext context,
  WidgetRef ref, {
  List<String> trackKeys = const [],
}) async {
  final l10n = context.l10n;
  final store = ref.read(playlistStoreProvider);
  final toastAt = _stable(context);
  final name = await _askName(
    context,
    title: l10n.music_newPlaylist,
    initial: l10n.music_newPlaylistDefaultName,
    confirm: l10n.music_create,
  );
  if (name == null) return null;
  final id = await store.createPlaylist(name, trackKeys: trackKeys);
  if (toastAt.mounted) {
    AppToast.show(
      toastAt,
      l10n.music_playlistCreated(name),
      icon: AppIcons.checkCircle,
    );
  }
  return id;
}

Future<void> renamePlaylist(
  BuildContext context,
  WidgetRef ref,
  ResolvedPlaylist playlist,
) async {
  final l10n = context.l10n;
  final store = ref.read(playlistStoreProvider);
  final name = await _askName(
    context,
    title: l10n.music_renamePlaylistTitle,
    initial: playlist.name ?? '',
    confirm: l10n.music_save,
  );
  if (name == null || name == playlist.name) return;
  await store.renamePlaylist(playlist.id, name);
}

/// 问一下再删除歌单。删了返回 true
Future<bool> deletePlaylist(
  BuildContext context,
  WidgetRef ref,
  ResolvedPlaylist playlist,
) async {
  final l10n = context.l10n;
  final store = ref.read(playlistStoreProvider);
  final toastAt = _stable(context);
  final ok = await showAppSheet<bool>(
    context,
    builder: (context) => _SheetBody(
      title: l10n.music_deletePlaylistTitle(playlist.name ?? ''),
      message: l10n.music_deletePlaylistMessage,
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: l10n.music_delete,
          icon: AppIcons.trash,
          variant: AppButtonVariant.destructive,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await store.deletePlaylist(playlist.id);
  if (toastAt.mounted) {
    AppToast.show(toastAt, l10n.music_playlistDeleted, icon: AppIcons.trash);
  }
  return true;
}

/// 把歌加到歌单：弹出歌单列表（最上面是「新建歌单」），选了就加，然后提示
Future<void> showAddToPlaylist(
  BuildContext context,
  WidgetRef ref,
  List<String> trackKeys,
) async {
  final l10n = context.l10n;
  final store = ref.read(playlistStoreProvider);
  final toastAt = _stable(context);
  // 选了哪个歌单；'' 表示「新建歌单」
  final picked = await showAppSheet<String>(
    context,
    builder: (_) => const _PlaylistPicker(),
  );
  if (picked == null || !context.mounted) return;
  if (picked.isEmpty) {
    await createPlaylist(context, ref, trackKeys: trackKeys);
    return;
  }
  final name =
      ref.read(playlistDetailProvider(picked))?.name ?? l10n.music_kindPlaylist;
  final added = await store.addToPlaylist(picked, trackKeys);
  if (!toastAt.mounted) return;
  AppToast.show(
    toastAt,
    added == 0
        ? l10n.music_alreadyInPlaylist(name)
        : l10n.music_addedToPlaylist(name),
    icon: added == 0 ? null : AppIcons.checkCircle,
  );
}

class _PlaylistPicker extends ConsumerWidget {
  const _PlaylistPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final library = ref.watch(musicLibraryProvider);
    final lists = ref.watch(userPlaylistsProvider);
    final cover = mobile ? CoverSizes.listMobile : CoverSizes.listDesktop;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.music_addToPlaylistTitle, style: t.text.title),
        const SizedBox(height: AppSpacing.md),
        AppListTile(
          leading: SizedBox.square(
            dimension: cover,
            child: Icon(
              AppIcons.plus,
              size: AppIconSizes.list,
              color: t.colors.accentInk,
            ),
          ),
          title: l10n.music_newPlaylist,
          onTap: () => Navigator.of(context).pop(''),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final p in lists)
                AppListTile(
                  leading: TrackCover(
                    file: p.coverFile == null
                        ? null
                        : library.coverFile(p.coverFile!),
                    size: cover,
                  ),
                  title: p.name ?? '',
                  subtitle: l10n.music_metaSongs(p.items.length),
                  onTap: () => Navigator.of(context).pop(p.id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 输入歌单名（新建、改名）。去掉首尾空格；名字是空的时不能确定。取消返回 null
Future<String?> _askName(
  BuildContext context, {
  required String title,
  required String initial,
  required String confirm,
}) => showAppSheet<String>(
  context,
  builder: (_) => _NameSheet(title: title, initial: initial, confirm: confirm),
);

class _NameSheet extends StatefulWidget {
  const _NameSheet({
    required this.title,
    required this.initial,
    required this.confirm,
  });

  final String title;
  final String initial;
  final String confirm;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  // 预先全选：直接打字就替换掉
  late final TextEditingController _name =
      TextEditingController(text: widget.initial)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.initial.length,
        );

  @override
  void initState() {
    super.initState();
    _name.addListener(_changed);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  String get _value => _name.text.trim();

  void _submit() {
    if (_value.isEmpty) return;
    Navigator.of(context).pop(_value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _SheetBody(
      title: widget.title,
      field: AppTextField(
        controller: _name,
        placeholder: l10n.music_playlistName,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        AppButton(
          label: l10n.common_cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: widget.confirm,
          variant: AppButtonVariant.primary,
          onPressed: _value.isEmpty ? null : _submit,
        ),
      ],
    );
  }
}

/// Sheet 里的内容：标题、说明或输入框、右下角的按钮
class _SheetBody extends StatelessWidget {
  const _SheetBody({
    required this.title,
    this.message,
    this.field,
    required this.actions,
  });

  final String title;
  final String? message;
  final Widget? field;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: t.text.title),
        if (message != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            message!,
            style: t.text.body.copyWith(color: t.colors.textSecondary),
          ),
        ],
        if (field != null) ...[const SizedBox(height: AppSpacing.lg), field!],
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: actions,
        ),
      ],
    );
  }
}

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/otp_now.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_avatar.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/otp_code.dart';

/// 列表里的一条：头像、名字、用户名（没有时是分组）；有验证码的右边直接显示，点一下复制。
/// 点整行打开条目（[onOpen]：窄的时候推入条目页，宽屏两栏时在右边显示）；
/// 右键（手机长按）有复制、常用、删除。
class EntryRow extends ConsumerWidget {
  const EntryRow({
    super.key,
    required this.entry,
    required this.onOpen,
    this.selected = false,
  });

  final VaultEntry entry;
  final VoidCallback onOpen;

  /// 宽屏两栏时，右边显示的就是这一条
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final e = entry;
    final user = e.username.trim();
    final subtitle = user.isNotEmpty && user != entryDisplayTitle(e)
        ? user
        : (e.group.isNotEmpty ? e.group : null);
    final otp = e.otp;
    return AppContextMenu(
      entries: [
        if (e.username.isNotEmpty)
          AppMenuItem(
            label: l10n.authenticator_copyWhat(
              l10n.authenticator_fieldUsername,
            ),
            icon: AppIcons.user,
            onSelected: () => unawaited(
              copyEntryText(
                context,
                ref,
                e.username,
                l10n.authenticator_fieldUsername,
              ),
            ),
          ),
        if (e.password.isNotEmpty)
          AppMenuItem(
            label: l10n.authenticator_copyWhat(
              l10n.authenticator_fieldPassword,
            ),
            icon: AppIcons.password,
            onSelected: () => unawaited(
              copyEntryText(
                context,
                ref,
                e.password,
                l10n.authenticator_fieldPassword,
              ),
            ),
          ),
        if (otp != null)
          AppMenuItem(
            label: l10n.authenticator_copyWhat(l10n.authenticator_fieldOtp),
            icon: AppIcons.lockKey,
            onSelected: () => _copyCode(context, ref, otp),
          ),
        const AppMenuDivider(),
        AppMenuItem(
          label: e.favorite
              ? l10n.authenticator_unfavorite
              : l10n.authenticator_favorite,
          icon: AppIcons.star,
          onSelected: () => toggleFavorite(ref, e.id),
        ),
        AppMenuItem(
          label: l10n.authenticator_delete,
          icon: AppIcons.trash,
          destructive: true,
          onSelected: () => unawaited(deleteEntry(context, ref, e.id)),
        ),
      ],
      child: AppListTile(
        leading: EntryAvatar(title: entryDisplayTitle(e)),
        title: entryTitle(context, e),
        subtitle: subtitle,
        trailing: otp == null
            ? (e.favorite ? const _FavoriteMark() : null)
            : _CopyCode(otp: otp, onCopy: () => _copyCode(context, ref, otp)),
        selected: selected,
        onTap: onOpen,
      ),
    );
  }

  void _copyCode(BuildContext context, WidgetRef ref, OtpParams otp) {
    // 复制的是点下去这一刻的验证码
    final code = totpCode(otp, ref.read(otpNowProvider));
    unawaited(
      copyEntryText(context, ref, code, context.l10n.authenticator_fieldOtp),
    );
  }
}

class _FavoriteMark extends StatelessWidget {
  const _FavoriteMark();

  @override
  Widget build(BuildContext context) =>
      Icon(AppIcons.starFill, color: context.tokens.colors.warning);
}

/// 行右边的验证码：自己是一个按钮（点了复制，不打开条目）
class _CopyCode extends StatelessWidget {
  const _CopyCode({required this.otp, required this.onCopy});

  final OtpParams otp;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    return Pressable(
      onPressed: onCopy,
      pressScale: null,
      semanticLabel: context.l10n.authenticator_copyWhat(
        context.l10n.authenticator_fieldOtp,
      ),
      builder: (context, states) => FocusRing(
        visible: states.contains(WidgetState.focused),
        radius: t.radii.sm,
        child: AnimatedSurface(
          stateKey: states.key,
          radius: t.radii.sm,
          color: states.contains(WidgetState.pressed)
              ? c.fillStrong
              : states.contains(WidgetState.hovered)
              ? c.fill
              : const Color(0x00000000),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: OtpCode(otp: otp),
          ),
        ),
      ),
    );
  }
}

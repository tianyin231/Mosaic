import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/otp_now.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/otp_code.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/page_frame.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/value_row.dart';

/// 条目详情（模块说明第 2、3 节）：验证码大字显示；每一项点一下复制；
/// 密码和「显示成圆点」的字段默认是圆点，点眼睛显示。只显示填了的项。
class EntryDetail extends ConsumerStatefulWidget {
  const EntryDetail({
    super.key,
    required this.entry,
    required this.onEdit,
    required this.onDelete,
    this.showBack = true,
  });

  final VaultEntry entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// 宽屏两栏的右边是 false：不放返回按钮
  final bool showBack;

  @override
  ConsumerState<EntryDetail> createState() => _EntryDetailState();
}

class _EntryDetailState extends ConsumerState<EntryDetail> {
  // 点了眼睛、正在显示的：'password' 或字段的 id。离开页面就忘掉
  final Set<String> _revealed = {};

  void _toggle(String key) => setState(
    () => _revealed.contains(key) ? _revealed.remove(key) : _revealed.add(key),
  );

  void _copy(String text, String what) =>
      unawaited(copyEntryText(context, ref, text, what));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final e = widget.entry;
    final otp = e.otp;
    final rows = <Widget>[
      if (e.username.isNotEmpty)
        ValueRow(
          label: l10n.authenticator_fieldUsername,
          value: e.username,
          onCopy: () => _copy(e.username, l10n.authenticator_fieldUsername),
        ),
      if (e.password.isNotEmpty)
        ValueRow(
          label: l10n.authenticator_fieldPassword,
          value: e.password,
          secret: true,
          revealed: _revealed.contains('password'),
          onToggle: () => _toggle('password'),
          onCopy: () => _copy(e.password, l10n.authenticator_fieldPassword),
        ),
      for (final url in e.urls)
        ValueRow(
          label: l10n.authenticator_fieldUrl,
          value: url,
          onCopy: () => _copy(url, l10n.authenticator_fieldUrl),
        ),
    ];
    final fieldRows = <Widget>[
      for (final f in e.fields)
        ValueRow(
          label: f.label.isEmpty ? l10n.authenticator_unnamedField : f.label,
          value: f.value,
          secret: f.hidden,
          revealed: _revealed.contains(f.id),
          onToggle: () => _toggle(f.id),
          onCopy: () => _copy(
            f.value,
            f.label.isEmpty ? l10n.authenticator_unnamedField : f.label,
          ),
        ),
    ];
    final nothing =
        otp == null && rows.isEmpty && fieldRows.isEmpty && e.notes.isEmpty;
    const gap = SizedBox(height: AppSpacing.xl);

    return VaultPageFrame(
      header: AppPageHeader(
        title: entryTitle(context, e),
        subtitle: e.group.isEmpty ? null : e.group,
        showBack: widget.showBack,
        actions: [
          AppIconButton(
            icon: AppIcons.star,
            selectedIcon: AppIcons.starFill,
            selected: e.favorite,
            tooltip: e.favorite
                ? l10n.authenticator_unfavorite
                : l10n.authenticator_favorite,
            onPressed: () => toggleFavorite(ref, e.id),
          ),
          AppIconButton(
            icon: AppIcons.trash,
            tooltip: l10n.authenticator_delete,
            onPressed: widget.onDelete,
          ),
          AppButton(
            label: l10n.authenticator_edit,
            icon: AppIcons.pencilSimple,
            onPressed: widget.onEdit,
          ),
        ],
      ),
      children: [
        if (otp != null) ...[
          SettingsGroup(
            title: l10n.authenticator_fieldOtp,
            children: [_OtpRow(otp: otp, onCopy: _copyCode)],
          ),
          gap,
        ],
        if (rows.isNotEmpty) ...[SettingsGroup(children: rows), gap],
        if (fieldRows.isNotEmpty) ...[
          SettingsGroup(
            title: l10n.authenticator_sectionFields,
            children: fieldRows,
          ),
          gap,
        ],
        if (e.notes.isNotEmpty)
          SettingsGroup(
            title: l10n.authenticator_fieldNotes,
            children: [NotesRow(text: e.notes)],
          ),
        if (nothing) _EmptyHint(onEdit: widget.onEdit),
      ],
    );
  }

  void _copyCode(OtpParams otp) {
    final code = totpCode(otp, ref.read(otpNowProvider));
    _copy(code, context.l10n.authenticator_fieldOtp);
  }
}

class _OtpRow extends StatelessWidget {
  const _OtpRow({required this.otp, required this.onCopy});

  final OtpParams otp;
  final ValueChanged<OtpParams> onCopy;

  @override
  Widget build(BuildContext context) {
    final pad = SettingsRow.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, AppSpacing.md, pad, AppSpacing.md),
      child: Row(
        children: [
          OtpCode(otp: otp, large: true),
          const Spacer(),
          AppIconButton(
            icon: AppIcons.copy,
            tooltip: context.l10n.authenticator_copyWhat(
              context.l10n.authenticator_fieldOtp,
            ),
            onPressed: () => onCopy(otp),
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.onEdit});

  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.authenticator_detailEmpty,
          style: t.text.callout.copyWith(color: t.colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: context.l10n.authenticator_edit,
          icon: AppIcons.pencilSimple,
          variant: AppButtonVariant.primary,
          onPressed: onEdit,
        ),
      ],
    );
  }
}

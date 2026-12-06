import 'dart:async';

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/otp_uri.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_draft.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/fields_editor.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/form_parts.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/generator_sheet.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/otp_editor.dart';

/// 新建、编辑共用的表单（模块说明第 3 节）：名称、用户名、密码、网址在上面；
/// 验证码、其他字段点了「添加」才出现；最后是备注和分组。每一项都可以空着。
class EntryForm extends StatefulWidget {
  const EntryForm({
    super.key,
    required this.draft,
    required this.newId,
    required this.onChanged,
    this.autofocus = false,
  });

  final EntryDraft draft;

  /// 新字段的 id
  final String Function() newId;

  /// 内容变了（外面据此判断能不能存、要不要问「放弃修改」）
  final VoidCallback onChanged;

  /// 新建时光标先放在名称上
  final bool autofocus;

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  bool _showPassword = false;

  EntryDraft get _d => widget.draft;

  void _change(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  void _changed(String _) => widget.onChanged();

  /// 打开密码生成器，选了「使用这个密码」就填进密码框（显示出来，刚才已经看过了）
  Future<void> _generate() async {
    final password = await showGeneratorSheet(context);
    if (password == null || !mounted) return;
    _change(() {
      _d.password.text = password;
      _showPassword = true;
    });
  }

  /// 验证链接里有服务名、账号：名称、用户名还空着就填上
  void _onLink(OtpUri link) {
    if (_d.title.text.trim().isEmpty && link.issuer.isNotEmpty) {
      _d.title.text = link.issuer;
    }
    if (_d.username.text.trim().isEmpty && link.account.isNotEmpty) {
      _d.username.text = link.account;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: AppSpacing.xl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          children: [
            FormRow(
              label: l10n.authenticator_fieldTitle,
              child: AppTextField(
                controller: _d.title,
                placeholder: l10n.authenticator_titlePlaceholder,
                autofocus: widget.autofocus,
                textInputAction: TextInputAction.next,
                onChanged: _changed,
              ),
            ),
            FormRow(
              label: l10n.authenticator_fieldUsername,
              child: AppTextField(
                controller: _d.username,
                placeholder: l10n.authenticator_usernamePlaceholder,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                onChanged: _changed,
              ),
            ),
            FormRow(
              label: l10n.authenticator_fieldPassword,
              child: AppTextField(
                controller: _d.password,
                placeholder: l10n.authenticator_passwordPlaceholder,
                obscureText: !_showPassword,
                sensitive: true,
                textInputAction: TextInputAction.next,
                onChanged: _changed,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIconButton(
                      icon: AppIcons.magicWand,
                      tooltip: l10n.authenticator_generate,
                      onPressed: () => unawaited(_generate()),
                    ),
                    AppIconButton(
                      icon: _showPassword ? AppIcons.eyeSlash : AppIcons.eye,
                      tooltip: _showPassword
                          ? l10n.authenticator_hide
                          : l10n.authenticator_show,
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                    ),
                  ],
                ),
              ),
            ),
            for (final (i, u) in _d.urls.indexed)
              FormRow(
                key: ObjectKey(u),
                label: i == 0 ? l10n.authenticator_fieldUrl : null,
                child: AppTextField(
                  controller: u,
                  placeholder: l10n.authenticator_urlPlaceholder,
                  icon: AppIcons.linkSimple,
                  keyboardType: TextInputType.url,
                  onChanged: _changed,
                  trailing: _d.urls.length > 1
                      ? AppIconButton(
                          icon: AppIcons.minus,
                          tooltip: l10n.authenticator_removeUrl,
                          onPressed: () => _change(() {
                            _d.urls.remove(u);
                            _disposeLater(u.dispose);
                          }),
                        )
                      : null,
                ),
              ),
          ],
        ),
        FormActions(
          children: [
            AppButton(
              label: l10n.authenticator_addUrl,
              icon: AppIcons.plus,
              variant: AppButtonVariant.plain,
              onPressed: () =>
                  _change(() => _d.urls.add(TextEditingController())),
            ),
          ],
        ),
        gap,
        if (_d.otp case final otp?)
          OtpEditor(
            key: ObjectKey(otp),
            draft: otp,
            onLink: _onLink,
            onChanged: widget.onChanged,
            onRemove: () => _change(() {
              _d.otp = null;
              _disposeLater(otp.dispose);
            }),
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: l10n.authenticator_addOtp,
              icon: AppIcons.lockKey,
              onPressed: () => _change(() => _d.otp = OtpDraft()),
            ),
          ),
        gap,
        FieldsEditor(fields: _d.fields, onChanged: () => _change(() {})),
        FormActions(
          children: [
            AppButton(
              label: l10n.authenticator_addField,
              icon: AppIcons.textbox,
              onPressed: () => _change(
                () => _d.fields.add(FieldDraft.blank(widget.newId())),
              ),
            ),
          ],
        ),
        gap,
        SettingsGroup(
          children: [
            FormRow(
              label: l10n.authenticator_fieldNotes,
              child: AppTextField(
                controller: _d.notes,
                placeholder: l10n.authenticator_notesPlaceholder,
                maxLines: null,
                onChanged: _changed,
              ),
            ),
            FormRow(
              label: l10n.authenticator_fieldGroup,
              child: AppTextField(
                controller: _d.group,
                placeholder: l10n.authenticator_groupPlaceholder,
                icon: AppIcons.tag,
                onChanged: _changed,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 输入框这一帧还在用它，画完再释放
  static void _disposeLater(VoidCallback dispose) =>
      WidgetsBinding.instance.addPostFrameCallback((_) => dispose());
}

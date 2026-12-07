import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/platform/clipboard_image.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/core/platform/qr_camera.dart';
import 'package:mosaic/core/utils/qr_reader.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/data/backup_files.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/otp_uri.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/ui/pages/qr_scan_page.dart';
import 'package:mosaic/modules/authenticator/ui/vault_texts.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_draft.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/form_parts.dart';

/// 选的图片最大多少：再大的多半不是截图、二维码照片
const int maxQrImageFileBytes = 30 * 1024 * 1024;

/// 表单里的「验证码」卡片：密钥（或验证链接）、认二维码、高级参数、去掉验证码。
///
/// 粘贴了验证链接（或者从二维码里认出来）就马上换成密钥、填好参数，并把链接里的服务名、账号交给
/// [onLink]（名称、用户名还空着时填进去）。二维码（ADR-0024）：「扫码」（有相机的系统，现在是安卓）、
/// 「粘贴截图」（能读剪贴板图片的系统，现在是 Windows）、「从图片识别…」（都有）
class OtpEditor extends ConsumerStatefulWidget {
  const OtpEditor({
    super.key,
    required this.draft,
    required this.onRemove,
    required this.onLink,
    required this.onChanged,
  });

  final OtpDraft draft;
  final VoidCallback onRemove;
  final ValueChanged<OtpUri> onLink;
  final VoidCallback onChanged;

  @override
  ConsumerState<OtpEditor> createState() => _OtpEditorState();
}

class _OtpEditorState extends ConsumerState<OtpEditor> {
  /// 正在认二维码（按钮点不了）
  bool _reading = false;

  void _secretChanged(String _) {
    final d = widget.draft;
    d.error = null;
    d.filledFromLink = false;
    final link = d.applyLinkIfAny();
    if (link != null) widget.onLink(link);
    setState(() {});
    widget.onChanged();
  }

  /// 「从图片识别…」：选一张图片
  Future<void> _fromImage() => _readQr((l10n) async {
    final file = await ref
        .read(backupFilesProvider)
        .pickImage(title: l10n.authenticator_qrPickTitle);
    if (file == null) return const _QrCancelled();
    if ((file.length ?? 0) > maxQrImageFileBytes) {
      throw const QrImageException();
    }
    final bytes = await file.read();
    if (bytes.length > maxQrImageFileBytes) throw const QrImageException();
    return _QrText(await readQrFromImageFile(bytes));
  });

  /// 「扫码」：相机（扫码页只在扫到验证码时才回来，别的二维码在那边提示）
  Future<void> _fromCamera() => _readQr((l10n) async {
    final text = await scanOtpQrCode(context);
    return text == null ? const _QrCancelled() : _QrText(text);
  });

  /// 「粘贴截图」：剪贴板里的图片
  Future<void> _fromClipboard() => _readQr((l10n) async {
    final dib = await ref.read(clipboardImageProvider).readDib();
    if (dib == null) return const _QrNoClipboardImage();
    return _QrText(await readQrFromDib(dib));
  });

  /// 认二维码：认出验证链接（或密钥）就填进去；别的情况提示一句。**认出来的内容不进日志**
  Future<void> _readQr(
    Future<_QrRead> Function(AppLocalizations l10n) read,
  ) async {
    if (_reading) return;
    final l10n = context.l10n;
    final log = ref.read(moduleContextProvider(authenticatorModuleId)).log;
    final toastAt = Navigator.of(context, rootNavigator: true).context;
    void toast(String message) {
      if (toastAt.mounted) {
        AppToast.show(toastAt, message, icon: AppIcons.warningCircle);
      }
    }

    setState(() => _reading = true);
    _QrRead result;
    try {
      result = await read(l10n);
    } on QrImageException {
      log.info('认二维码：读不了这张图片');
      result = const _QrUnreadable();
    } on ClipboardImageException {
      result = const _QrClipboardBusy();
    } on Exception catch (e) {
      // 选文件、读文件出错：只记类型（信息里可能有路径）
      log.warning('认二维码出错：${e.runtimeType}');
      result = const _QrUnreadable();
    } finally {
      if (mounted) setState(() => _reading = false);
    }
    if (!mounted) return;
    switch (result) {
      case _QrCancelled():
        return;
      case _QrNoClipboardImage():
        toast(l10n.authenticator_qrNoClipboardImage);
      case _QrClipboardBusy():
        toast(l10n.authenticator_qrClipboardBusy);
      case _QrUnreadable():
        toast(l10n.authenticator_qrUnreadable);
      case _QrText(text: null):
        log.info('认二维码：没找到');
        toast(l10n.authenticator_qrNotFound);
      case _QrText(:final text?):
        final kind = _applyQr(text.trim());
        // 只记是哪一种，不记内容
        log.info('认二维码：${kind.name}');
        switch (kind) {
          case OtpQrKind.link || OtpQrKind.secret:
            break;
          case OtpQrKind.migration:
            toast(l10n.authenticator_qrMigration);
          case OtpQrKind.other:
            toast(l10n.authenticator_qrNotOtp);
        }
    }
  }

  /// 认出来的文字：验证链接、只有密钥的二维码（少见）填进密钥框，和粘贴一样；
  /// 谷歌身份验证器「转移账号」的、别的二维码（网址之类）不填
  OtpQrKind _applyQr(String text) {
    final kind = otpQrKindOf(text);
    if (kind == OtpQrKind.link || kind == OtpQrKind.secret) {
      widget.draft.secret.text = text;
      _secretChanged(text);
    }
    return kind;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = widget.draft;
    final error = d.error;
    final canPaste = ref.watch(clipboardImageProvider).supported;
    final canScan = ref.watch(qrCameraProvider).supported;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l10n.authenticator_fieldOtp,
          children: [
            FormRow(
              below: error != null
                  ? FormMessage(otpProblemText(context, error), error: true)
                  : d.filledFromLink
                  ? FormMessage(l10n.authenticator_otpFromLink)
                  : null,
              child: AppTextField(
                controller: d.secret,
                placeholder: l10n.authenticator_otpSecretPlaceholder,
                icon: AppIcons.lockKey,
                sensitive: true,
                onChanged: _secretChanged,
              ),
            ),
            if (d.showAdvanced) ..._advanced(context, d),
          ],
        ),
        FormActions(
          children: [
            if (canScan)
              AppButton(
                label: l10n.authenticator_qrScan,
                icon: AppIcons.qrCode,
                variant: AppButtonVariant.plain,
                onPressed: _reading ? null : () => unawaited(_fromCamera()),
              ),
            if (canPaste)
              AppButton(
                label: l10n.authenticator_qrPasteScreenshot,
                icon: AppIcons.clipboardText,
                variant: AppButtonVariant.plain,
                onPressed: _reading ? null : () => unawaited(_fromClipboard()),
              ),
            AppButton(
              label: _reading
                  ? l10n.authenticator_qrReading
                  : l10n.authenticator_qrFromImage,
              icon: AppIcons.image,
              variant: AppButtonVariant.plain,
              onPressed: _reading ? null : () => unawaited(_fromImage()),
            ),
            if (!d.showAdvanced)
              AppButton(
                label: l10n.authenticator_otpAdvanced,
                icon: AppIcons.slidersHorizontal,
                variant: AppButtonVariant.plain,
                onPressed: () => setState(() => d.showAdvanced = true),
              ),
            AppButton(
              label: l10n.authenticator_removeOtp,
              icon: AppIcons.minus,
              variant: AppButtonVariant.plain,
              onPressed: widget.onRemove,
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _advanced(BuildContext context, OtpDraft d) {
    final l10n = context.l10n;
    // 手机上一行放不下名字和三段的选择：选择放到名字下面、占满整行
    final mobile = context.tokens.formFactor == FormFactor.mobile;
    void changed(VoidCallback change) {
      setState(() {
        change();
        d.error = null;
      });
      widget.onChanged();
    }

    return [
      SettingsRow(
        label: l10n.authenticator_otpAlgorithm,
        stacked: mobile,
        trailing: SegmentedControl<OtpAlgorithm>(
          expand: mobile,
          segments: [
            for (final a in OtpAlgorithm.values)
              AppSegment(value: a, label: a.label),
          ],
          selected: d.algorithm,
          onChanged: (a) => changed(() => d.algorithm = a),
        ),
      ),
      SettingsRow(
        label: l10n.authenticator_otpDigits,
        stacked: mobile,
        trailing: SegmentedControl<int>(
          expand: mobile,
          segments: [
            for (final n in supportedOtpDigits)
              AppSegment(value: n, label: '$n'),
          ],
          selected: d.digits,
          onChanged: (n) => changed(() => d.digits = n),
        ),
      ),
      FormRow(
        label: l10n.authenticator_otpPeriod,
        child: AppTextField(
          controller: d.period,
          keyboardType: TextInputType.number,
          onChanged: (_) => changed(() {}),
        ),
      ),
    ];
  }
}

/// 认二维码这一步的结果
sealed class _QrRead {
  const _QrRead();
}

/// 选图片时取消了
final class _QrCancelled extends _QrRead {
  const _QrCancelled();
}

final class _QrNoClipboardImage extends _QrRead {
  const _QrNoClipboardImage();
}

final class _QrClipboardBusy extends _QrRead {
  const _QrClipboardBusy();
}

final class _QrUnreadable extends _QrRead {
  const _QrUnreadable();
}

/// 读出来了：[text] 是二维码里的文字，没找到二维码是 null
final class _QrText extends _QrRead {
  const _QrText(this.text);

  final String? text;
}

/// 二维码里是什么

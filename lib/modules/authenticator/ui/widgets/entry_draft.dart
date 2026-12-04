import 'package:flutter/widgets.dart';

import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/otp_uri.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

/// 编辑表单里还没存的内容（新建和编辑共用）。输入框的 controller 都在这里，用完要 [dispose]。
///
/// 存的时候（[toEntry]）：名称、用户名、分组、网址去掉首尾空格，空的网址、名字和内容都空的字段丢掉；
/// 密码、备注、字段内容原样存（空格可能是故意的）。条目里不认识的内容（`extra`）原样留着。
class EntryDraft {
  EntryDraft(VaultEntry? e)
    : title = TextEditingController(text: e?.title),
      username = TextEditingController(text: e?.username),
      password = TextEditingController(text: e?.password),
      notes = TextEditingController(text: e?.notes),
      group = TextEditingController(text: e?.group),
      urls = [for (final u in e?.urls ?? const <String>[]) _ctrl(u)],
      otp = e?.otp == null ? null : OtpDraft(e!.otp),
      fields = [
        for (final f in e?.fields ?? const <VaultField>[]) FieldDraft(f),
      ] {
    if (urls.isEmpty) urls.add(_ctrl(''));
    _initial = signature;
  }

  final TextEditingController title;
  final TextEditingController username;
  final TextEditingController password;
  final TextEditingController notes;
  final TextEditingController group;

  /// 网址，至少有一个输入框（空的不存）
  final List<TextEditingController> urls;

  /// 验证码；null 表示没有（点「添加验证码」才有）
  OtpDraft? otp;

  final List<FieldDraft> fields;

  late final String _initial;

  /// 和打开表单时比，有没有改过
  bool get dirty => signature != _initial;

  /// 什么都没填（新建时这样不让存）
  bool get isEmpty =>
      [
        title,
        username,
        password,
        notes,
        group,
        ...urls,
      ].every((c) => c.text.trim().isEmpty) &&
      otp == null &&
      fields.every((f) => f.isEmpty);

  /// 表单内容拼成一串，用来判断改没改过（只在内存里，不记日志）
  String get signature => [
    title.text,
    username.text,
    password.text,
    notes.text,
    group.text,
    for (final u in urls) u.text,
    otp?.signature ?? '',
    for (final f in fields) f.signature,
  ].join('\u0000');

  /// 按表单内容生成条目（以 [base] 为底，留着它不认识的内容）。
  /// 验证码不对时返回 null，错误写进 [OtpDraft.error]。
  VaultEntry? toEntry(VaultEntry base) {
    final OtpParams? otpParams;
    final o = otp;
    if (o == null) {
      otpParams = null;
    } else {
      otpParams = o.validate();
      if (otpParams == null) return null;
    }
    final byId = {for (final f in base.fields) f.id: f};
    return base.copyWith(
      title: title.text.trim(),
      username: username.text.trim(),
      password: password.text,
      urls: [
        for (final u in urls)
          if (u.text.trim().isNotEmpty) u.text.trim(),
      ],
      otp: otpParams,
      // 原来有、现在去掉了；原来就没有的（可能是解不出、原样留着的），不去动它
      clearOtp: otpParams == null && base.otp != null,
      notes: notes.text,
      group: group.text.trim(),
      fields: [
        for (final f in fields)
          if (!f.isEmpty) f.toField(byId[f.id]),
      ],
    );
  }

  void dispose() {
    for (final c in [title, username, password, notes, group, ...urls]) {
      c.dispose();
    }
    otp?.dispose();
    for (final f in fields) {
      f.dispose();
    }
  }

  static TextEditingController _ctrl(String text) =>
      TextEditingController(text: text);
}

/// 表单里的验证码：密钥（或粘贴的验证链接）+ 高级参数。
class OtpDraft {
  OtpDraft([OtpParams? otp])
    : secret = TextEditingController(text: otp?.secret),
      period = TextEditingController(text: '${otp?.period ?? 30}'),
      algorithm = otp?.algorithm ?? OtpAlgorithm.sha1,
      digits = otp?.digits ?? 6,
      showAdvanced =
          otp != null &&
          (otp.algorithm != OtpAlgorithm.sha1 ||
              otp.digits != 6 ||
              otp.period != 30);

  final TextEditingController secret;
  final TextEditingController period;
  OtpAlgorithm algorithm;
  int digits;

  /// 「高级」展开着（参数不是默认值时打开表单就展开）
  bool showAdvanced;

  /// 上一次检查的问题（显示在输入框下面）；改了内容就清掉
  OtpProblem? error;

  /// 刚刚从验证链接里填好了（显示一句提示）
  bool filledFromLink = false;

  String get signature =>
      '${secret.text}|${algorithm.label}|$digits|${period.text}';

  /// 密钥框里是验证链接时，按链接填好密钥和参数，返回链接里的服务名和账号；
  /// 不是链接返回 null；链接不对时记下 [error]、返回 null。
  OtpUri? applyLinkIfAny() {
    final text = secret.text;
    if (!looksLikeOtpUri(text)) return null;
    try {
      final link = parseOtpUri(text);
      secret.text = link.otp.secret;
      algorithm = link.otp.algorithm;
      digits = link.otp.digits;
      period.text = '${link.otp.period}';
      error = null;
      filledFromLink = true;
      return link;
    } on OtpFormatException catch (e) {
      error = e.problem;
      return null;
    }
  }

  /// 检查并生成验证码设置；不对时记下 [error]、返回 null。
  OtpParams? validate() {
    if (looksLikeOtpUri(secret.text)) {
      // 还是链接（没能自动换成密钥）：再读一次，好报出具体哪里不对
      if (applyLinkIfAny() == null) return null;
    }
    final p = int.tryParse(period.text.trim());
    if (p == null) {
      error = OtpProblem.unsupportedPeriod;
      return null;
    }
    try {
      final otp = OtpParams(
        secret: secret.text,
        algorithm: algorithm,
        digits: digits,
        period: p,
      );
      error = null;
      return otp;
    } on OtpFormatException catch (e) {
      error = e.problem;
      return null;
    }
  }

  void dispose() {
    secret.dispose();
    period.dispose();
  }
}

/// 表单里的一个自定义字段。
class FieldDraft {
  FieldDraft(VaultField f)
    : id = f.id,
      label = TextEditingController(text: f.label),
      value = TextEditingController(text: f.value),
      hidden = f.hidden;

  FieldDraft.blank(this.id)
    : label = TextEditingController(),
      value = TextEditingController(),
      hidden = false;

  final String id;
  final TextEditingController label;
  final TextEditingController value;
  bool hidden;

  bool get isEmpty => label.text.trim().isEmpty && value.text.isEmpty;

  String get signature => '${label.text}|${value.text}|$hidden';

  /// [original] 是原来那个字段（留着它不认识的内容），新加的是 null
  VaultField toField(VaultField? original) {
    final l = label.text.trim();
    return original?.copyWith(label: l, value: value.text, hidden: hidden) ??
        VaultField(id: id, label: l, value: value.text, hidden: hidden);
  }

  void dispose() {
    label.dispose();
    value.dispose();
  }
}

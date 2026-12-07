import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

/// 导入文件最大多少（和栖钥一样 10 MB）：再大的多半选错了文件，也免得整个读进内存
const int maxImportFileBytes = 10 * 1024 * 1024;

/// 一次最多导入几个（和栖钥一样）
const int maxImportEntries = 5000;

/// 导入不了的原因（界面上各有说明）。**不带文件内容**，可以放心记日志
enum ImportProblem {
  /// 不认识这个文件（不是文字、不是认识的 JSON）
  notRecognized,

  /// 是空的
  empty,

  /// 一次超过 [maxImportEntries] 个
  tooMany,

  /// 一行一个的文字里，第 [ImportException.position] 行不对
  badLine,

  /// JSON 的账号数组里，第 [ImportException.position] 个不对
  badAccount,

  /// 超过 [maxImportFileBytes]
  tooLarge,

  /// 文件读不出来（没有权限、被别的程序占着）
  unreadable,

  /// 认得出格式，但内容坏了（缺字段、不是 base64、解开后不是条目）
  damaged,

  /// 格式对，版本号不认识
  unknownVersion,

  /// 更新版本的 Mosaic 做的（schema 比现在的大）
  tooNew,

  /// 备份密码不对，或者文件被改过（AES-GCM 分不出这两种）
  wrongPassword,
}

class ImportException implements Exception {
  const ImportException(
    this.problem, {
    this.position,
    this.lineProblem,
    this.otpProblem,
  });

  final ImportProblem problem;

  /// [ImportProblem.badLine]：第几行（文件里真正的行号）；[ImportProblem.badAccount]：第几个
  final int? position;

  /// 那一行哪里不对（和 [otpProblem] 只有一个）
  final ImportLineProblem? lineProblem;

  /// 那一行的验证码设置哪里不对
  final OtpProblem? otpProblem;

  @override
  String toString() =>
      'ImportException(${problem.name}'
      '${position == null ? '' : ' #$position'}'
      '${lineProblem == null ? '' : ' ${lineProblem!.name}'}'
      '${otpProblem == null ? '' : ' ${otpProblem!.name}'})';
}

/// 一行（一个账号）哪里不对；验证码设置本身的问题用 [OtpProblem]
enum ImportLineProblem {
  /// 没有表头的 CSV，每行要是「服务名称,账号,密钥」三格
  csvColumns,

  /// CSV 的双引号没配对（浏览器的 CSV：这一条从第几行开始）
  csvQuote,

  /// 不是基于时间的验证码（HOTP 等）
  notTotp,

  /// JSON 里这一项不是账号（不是对象）
  notAccount,
}

/// 为什么跳过
enum ImportSkip {
  /// 同一个 id 的已经有了（同一份备份导第二次；在「最近删除」里的也算）
  alreadyHave,

  /// 验证码一样（密钥、算法、位数、周期都一样）
  sameOtp,

  /// 浏览器的密码：网址的域名、用户名、密码都一样
  samePassword,
}

/// 导入前算好的结果：预览给用户看，确认后 [applyImport]
class ImportPlan {
  const ImportPlan({
    this.added = const [],
    this.otpFills = const [],
    this.skipped = const [],
    this.possibleDuplicates = const [],
  });

  /// 新加的条目
  final List<VaultEntry> added;

  /// 把验证码补进已有的条目：（本地条目的 id，导进来的验证码）
  final List<(String, OtpParams)> otpFills;

  /// 跳过的：（导进来的条目，原因）
  final List<(VaultEntry, ImportSkip)> skipped;

  /// [added] 里「可能重复」的：网址的域名、用户名和已有的（或前面导进来的）一样，密码不一样。
  /// 照样新加，预览里标出来，导入后用户自己看着删
  final List<VaultEntry> possibleDuplicates;

  /// 确认后什么都不会变
  bool get changesNothing => added.isEmpty && otpFills.isEmpty;
}

String _nameKey(VaultEntry e) =>
    '${e.title.trim().toLowerCase()}\u0000${e.username.trim().toLowerCase()}';

/// 合并规则 3 比的：每个网址的域名 + 用户名（不分大小写）。没有网址的没有
Set<String> _loginKeys(VaultEntry e) {
  final user = e.username.trim().toLowerCase();
  return {
    for (final url in e.urls)
      if (urlHost(url) case final host?) '${host.toLowerCase()}\u0000$user',
  };
}

/// 按模块说明 5.5 节的规则（编号和那里一样）算出导入 [incoming] 会怎样。
/// **已有的条目除了补验证码，什么都不改**：
///
/// 0. 同一个 id 已经有了：跳过（同一份备份导两次不会重复）
/// 1. 验证码一样的：跳过（和栖钥的规则一样）
/// 2. 导进来的有验证码，本地有一条名称和用户名都一样（不分大小写）、还没有验证码的：
///    把验证码补进那一条，不新建
/// 3. 浏览器的密码（[matchPasswords]）：网址的域名、用户名（不分大小写）、密码都一样的跳过；
///    域名和用户名一样、密码不一样的照样新加，记进 [ImportPlan.possibleDuplicates]
/// 4. 其他的都新加
/// 5. 新加的条目没有分组时，分组写成 [defaultGroup]（比如「栖钥」「Chrome」，方便导完了检查；
///    Mosaic 自己的备份是恢复，不改，传 null）
/// 6. 导进来的几条互相之间也按这些规则（同一个验证码只留第一条）；导进来的「最近删除」里的不要
ImportPlan planImport(
  VaultData local,
  Iterable<VaultEntry> incoming, {
  String? defaultGroup,
  bool matchPasswords = false,
}) {
  final ids = {for (final e in local.entries) e.id};
  final otps = {
    for (final e in local.active)
      if (e.otp != null) e.otp!,
  };
  // 名称 + 用户名 → 还没有验证码的本地条目（同名的几条只补第一条）
  final fillable = <String, String>{};
  for (final e in local.active) {
    if (e.otp == null) fillable.putIfAbsent(_nameKey(e), () => e.id);
  }
  // 域名 + 用户名 → 这些登录用过的密码（规则 3）
  final logins = <String, Set<String>>{};
  if (matchPasswords) {
    for (final e in local.active) {
      for (final k in _loginKeys(e)) {
        (logins[k] ??= {}).add(e.password);
      }
    }
  }

  final added = <VaultEntry>[];
  final fills = <(String, OtpParams)>[];
  final skipped = <(VaultEntry, ImportSkip)>[];
  final duplicates = <VaultEntry>[];
  for (final e in incoming) {
    if (e.isDeleted) continue;
    if (ids.contains(e.id)) {
      skipped.add((e, ImportSkip.alreadyHave));
      continue;
    }
    final otp = e.otp;
    if (otp != null && otps.contains(otp)) {
      skipped.add((e, ImportSkip.sameOtp));
      continue;
    }
    final keys = matchPasswords ? _loginKeys(e) : const <String>{};
    if (keys.any((k) => logins[k]?.contains(e.password) ?? false)) {
      skipped.add((e, ImportSkip.samePassword));
      continue;
    }
    final maybeDuplicate = keys.any(logins.containsKey);
    if (otp != null) {
      final target = fillable.remove(_nameKey(e));
      if (target != null) {
        fills.add((target, otp));
        otps.add(otp);
        continue;
      }
      otps.add(otp);
    }
    for (final k in keys) {
      (logins[k] ??= {}).add(e.password);
    }
    ids.add(e.id);
    final group = defaultGroup;
    final entry = group != null && e.group.trim().isEmpty
        ? e.copyWith(group: group)
        : e;
    added.add(entry);
    if (maybeDuplicate) duplicates.add(entry);
  }
  return ImportPlan(
    added: added,
    otpFills: fills,
    skipped: skipped,
    possibleDuplicates: duplicates,
  );
}

/// 照 [plan] 改 [local]。补验证码的条目 `updatedAt` 改成 [now]；新加的条目原样加进来
/// （创建、修改时间是原来的，恢复备份后还是原来的样子）
VaultData applyImport(VaultData local, ImportPlan plan, DateTime now) {
  var next = local;
  for (final (id, otp) in plan.otpFills) {
    final e = next.byId(id);
    if (e == null || e.isDeleted || e.otp != null) continue;
    next = next.upsert(e.copyWith(otp: otp), now);
  }
  return next.appendAll(plan.added);
}

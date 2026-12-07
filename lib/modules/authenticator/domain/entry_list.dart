import 'package:mosaic/core/utils/pinyin.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

/// 条目在列表、标题里显示的名字：名称 → 用户名 → 第一个网址的域名。都没有时返回 null，
/// 界面显示「未命名」（`domain/` 里不放界面文字）。
String? entryDisplayTitle(VaultEntry e) {
  final title = e.title.trim();
  if (title.isNotEmpty) return title;
  final user = e.username.trim();
  if (user.isNotEmpty) return user;
  for (final url in e.urls) {
    final host = urlHost(url);
    if (host != null) return host;
  }
  return null;
}

/// 网址的域名（`https://www.github.com/login` → `github.com`）；不像网址时返回去掉空格的原文，空的返回 null。
String? urlHost(String url) {
  final text = url.trim();
  if (text.isEmpty) return null;
  final withScheme = text.contains('://') ? text : 'https://$text';
  final host = Uri.tryParse(withScheme)?.host ?? '';
  if (host.isEmpty) return text;
  return host.startsWith('www.') ? host.substring(4) : host;
}

/// 列表里的顺序：常用的在最上面，其余按显示的名字（中文按拼音），一样时先建的在前。
List<VaultEntry> sortEntries(Iterable<VaultEntry> entries) {
  final keyed = [
    for (final e in entries) (e, sortKeyOf(entryDisplayTitle(e) ?? '')),
  ];
  keyed.sort((a, b) {
    if (a.$1.favorite != b.$1.favorite) return a.$1.favorite ? -1 : 1;
    final byName = a.$2.compareTo(b.$2);
    if (byName != 0) return byName;
    return a.$1.createdAt.compareTo(b.$1.createdAt);
  });
  return [for (final k in keyed) k.$1];
}

/// 列表上方的分组筛选里有哪些分组：去掉首尾空格、去重，按名字排（中文按拼音）。没填分组的不算。
List<String> entryGroups(Iterable<VaultEntry> entries) {
  final groups = {
    for (final e in entries)
      if (e.group.trim().isNotEmpty) e.group.trim(),
  };
  final keyed = [for (final g in groups) (g, sortKeyOf(g))]
    ..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final k in keyed) k.$1];
}

/// 按分组筛选：[group] 为 null 时是全部；空字符串是「未分组」（没填分组的）；其余是这个分组。
/// 比较时去掉首尾空格（和 [entryGroups] 一样）。
List<VaultEntry> filterByGroup(List<VaultEntry> entries, String? group) {
  if (group == null) return entries;
  return [
    for (final e in entries)
      if (e.group.trim() == group) e,
  ];
}

/// 搜索：名称、用户名、网址、分组、备注、自定义字段的名字（中文能用拼音、首字母搜）。
/// **不搜密码、验证码密钥、自定义字段的内容**（模块说明第 2 节）。空的搜索词返回全部。
List<VaultEntry> searchEntries(List<VaultEntry> entries, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return entries;
  // 几个词可以分别对上不同的项（「github 工作」：名称是 GitHub、分组是工作）
  return [
    for (final e in entries)
      if (PinyinText.of(_texts(e).join('\n')).matches(q)) e,
  ];
}

/// 命令面板里的搜索（P6-8）：和列表的搜索一样（带拼音），显示的名字对上的排在前面，
/// 其余照列表的顺序（常用在上、按名字）。[entries] 是还在用的条目（不含最近删除）
List<VaultEntry> searchEntriesRanked(
  Iterable<VaultEntry> entries,
  String query,
) {
  final found = searchEntries(sortEntries(entries), query);
  final q = query.trim().toLowerCase();
  final byTitle = <VaultEntry>[];
  final rest = <VaultEntry>[];
  for (final e in found) {
    final title = entryDisplayTitle(e);
    (title != null && PinyinText.of(title).matches(q) ? byTitle : rest).add(e);
  }
  return [...byTitle, ...rest];
}

Iterable<String> _texts(VaultEntry e) sync* {
  if (e.title.isNotEmpty) yield e.title;
  if (e.username.isNotEmpty) yield e.username;
  yield* e.urls;
  if (e.group.isNotEmpty) yield e.group;
  if (e.notes.isNotEmpty) yield e.notes;
  for (final f in e.fields) {
    if (f.label.isNotEmpty) yield f.label;
  }
}

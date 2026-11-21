/// 命令面板的匹配规则（纯逻辑）：不分大小写，空格分开的每个词都要能在名字或关键词里找到。
///
/// 返回分数，越小越靠前；对不上返回 null。
/// - 0：名字以搜索词开头
/// - 1：名字里包含
/// - 2：只在关键词里找到
///
/// 暂时不支持拼音（2026-11-20 用户决定先不做），常用命令靠关键词。
int? matchScore(
  String query,
  String title, [
  List<String> keywords = const [],
]) {
  final words = query.trim().toLowerCase().split(RegExp(r'\s+'));
  if (words.length == 1 && words.first.isEmpty) return 0;
  final name = title.toLowerCase();
  final extra = [for (final k in keywords) k.toLowerCase()];
  var score = 0;
  for (final w in words) {
    if (name.startsWith(w)) continue;
    if (name.contains(w)) {
      score = score < 1 ? 1 : score;
      continue;
    }
    if (extra.any((k) => k.contains(w))) {
      score = 2;
      continue;
    }
    return null;
  }
  return score;
}

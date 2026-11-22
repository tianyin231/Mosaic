/// 曲库扫描的纯逻辑（不 import Flutter，方便测试）。
library;

/// 会被收进曲库的文件类型（小写扩展名，不带点）。
///
/// media_kit 都能放；标签读不出来的格式（比如 wma）也照样收录，标题用文件名。
const Set<String> audioExtensions = {
  'mp3',
  'flac',
  'm4a',
  'aac',
  'alac',
  'wav',
  'ogg',
  'oga',
  'opus',
  'aif',
  'aiff',
  'ape',
  'wma',
};

/// 文件的扩展名（小写，不带点）；没有扩展名时返回空字符串。
String extensionOf(String path) {
  final name = fileNameOf(path);
  final dot = name.lastIndexOf('.');
  return dot <= 0 ? '' : name.substring(dot + 1).toLowerCase();
}

bool isAudioFile(String path) => audioExtensions.contains(extensionOf(path));

/// 路径的最后一段（Windows 的 `\` 和 `/` 都认）。
String fileNameOf(String path) {
  final parts = path.split(RegExp(r'[\\/]'));
  return parts.lastWhere((p) => p.isNotEmpty, orElse: () => path);
}

/// 没有标题标签时的标题：去掉扩展名的文件名。
String titleFromFileName(String path) {
  final name = fileNameOf(path);
  final dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}

/// 判断文件变没变：大小和修改时间。
class FileStamp {
  const FileStamp({required this.size, required this.modifiedMs});

  final int size;
  final int modifiedMs;

  @override
  bool operator ==(Object other) =>
      other is FileStamp &&
      other.size == size &&
      other.modifiedMs == modifiedMs;

  @override
  int get hashCode => Object.hash(size, modifiedMs);
}

/// 一次扫描要做的事：哪些文件要（重新）读标签，哪些要从曲库里删掉。
class ScanPlan {
  const ScanPlan({required this.toRead, required this.toRemove});

  /// 新文件和变过的文件
  final List<String> toRead;

  /// 曲库里有、磁盘上找不到了的文件
  final List<String> toRemove;
}

/// 对比「曲库里记着的」和「磁盘上找到的」，算出要做什么。
///
/// [found] 里没变的文件不重新读（增量扫描）。
ScanPlan planScan({
  required Map<String, FileStamp> known,
  required Map<String, FileStamp> found,
}) {
  final toRead = [
    for (final MapEntry(:key, :value) in found.entries)
      if (known[key] != value) key,
  ]..sort();
  final toRemove = [
    for (final path in known.keys)
      if (!found.containsKey(path)) path,
  ]..sort();
  return ScanPlan(toRead: toRead, toRemove: toRemove);
}

/// 跨设备认同一首歌用的键（ADR-0003 第 4 条）：`标题|艺人|专辑|时长秒数`，
/// 统一小写、去掉首尾空格。同一首歌在电脑和手机上路径不同，但这个键一样。
///
/// 直接存这串文字（不取哈希），出问题时看得懂。
String trackKeyOf({
  required String title,
  String? artist,
  String? album,
  required int durationMs,
}) {
  String norm(String? s) => (s ?? '').trim().toLowerCase();
  final seconds = (durationMs / 1000).round();
  return '${norm(title)}|${norm(artist)}|${norm(album)}|$seconds';
}

/// 把字节算成一个短的十六进制指纹（FNV-1a 64 位）。封面按它去重：同一张专辑的歌只存一份封面。
String fingerprint(List<int> bytes) {
  // 64 位 FNV-1a；Dart 的 int 是 64 位，乘法溢出会自动回绕，正好是我们要的
  var hash = 0xcbf29ce484222325;
  const prime = 0x100000001b3;
  for (final b in bytes) {
    hash ^= b;
    hash *= prime;
  }
  // 结果可能是负数（最高位是 1），分成高低两半各转成 8 位十六进制
  final high = (hash >>> 32).toRadixString(16).padLeft(8, '0');
  final low = (hash & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return '$high$low';
}

/// [path] 是不是在 [root] 文件夹里面（或者就是它）。
bool isInsideRoot(String path, String root) {
  final r = _normPath(root);
  final p = _normPath(path);
  return p == r || p.startsWith('$r/');
}

/// 把 [folder] 加进曲库文件夹列表。
///
/// - 已经在列表里、或者在某个已有文件夹里面：返回 null（不用加）
/// - 它包含了已有的文件夹：用它替换掉那些（不重复扫描）
List<String>? addRoot(List<String> roots, String folder) {
  if (roots.any((r) => isInsideRoot(folder, r))) return null;
  return [
    for (final r in roots)
      if (!isInsideRoot(r, folder)) r,
    folder,
  ];
}

/// 比较路径用：统一斜杠、去掉结尾的斜杠；Windows 的盘符路径不分大小写
String _normPath(String path) {
  var s = path.replaceAll('\\', '/');
  while (s.length > 1 && s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  if (RegExp(r'^[A-Za-z]:').hasMatch(s)) s = s.toLowerCase();
  return s;
}

/// 选文件夹的结果变成本地路径（[pickDirectory] 返回的是 Uri）。
///
/// - 电脑上是 `file:` 地址，直接转
/// - 安卓上是系统「文件」选择器给的 `content://com.android.externalstorage.documents/tree/<卷>:<路径>`：
///   `primary` 是手机存储（`/storage/emulated/0`），其他卷（SD 卡、U 盘）是 `/storage/<卷 id>`。
///   有了读音频的权限，就能按路径直接读里面的歌
/// - 其他来源（比如「下载」「最近」这些虚拟位置）转不了，返回 null
///
/// [windows] 只给测试用（默认跟着当前系统）。
String? folderPathFromUri(Uri uri, {bool? windows}) {
  if (uri.scheme == 'file') {
    return _trimSeparator(uri.toFilePath(windows: windows));
  }
  if (uri.scheme != 'content' ||
      uri.host != 'com.android.externalstorage.documents') {
    return null;
  }
  final segs = uri.pathSegments;
  final i = segs.indexOf('tree');
  if (i < 0 || i + 1 >= segs.length) return null;
  // pathSegments 已经解码过一次（%3A → :，%2F → /）
  final docId = segs[i + 1];
  final colon = docId.indexOf(':');
  if (colon < 0) return null;
  final volume = docId.substring(0, colon);
  final rest = docId.substring(colon + 1);
  final base = volume == 'primary' ? '/storage/emulated/0' : '/storage/$volume';
  return rest.isEmpty ? base : '$base/$rest';
}

/// 去掉结尾的斜杠（`C:\\` 和 `/` 这种根目录保留）
String _trimSeparator(String path) {
  var s = path;
  while (s.length > 1 &&
      (s.endsWith('/') || s.endsWith('\\')) &&
      !RegExp(r'^[A-Za-z]:[\\/]$').hasMatch(s)) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

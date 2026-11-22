import 'dart:io';

/// 模块数据目录里的初始化记录 `init_log.txt`：每次 init 追加一行 UTC 时间，只留最近 [keep] 行。
///
/// 只是为了检查「模块的数据目录能读写」，没有别的用处。
class DemoInitLog {
  const DemoInitLog(this.dataDir, {this.keep = 5});

  final Directory dataDir;
  final int keep;

  File get _file =>
      File('${dataDir.path}${Platform.pathSeparator}init_log.txt');

  /// 记一次初始化
  Future<void> record(DateTime when) async {
    final lines = [...await read(), when.toUtc()];
    final kept = lines.skip(lines.length > keep ? lines.length - keep : 0);
    await _file.writeAsString(
      kept.map((t) => t.toIso8601String()).join('\n'),
      flush: true,
    );
  }

  /// 读出记录（从旧到新，UTC）。文件不存在或某行坏了就跳过
  Future<List<DateTime>> read() async {
    if (!await _file.exists()) return const [];
    final text = await _file.readAsString();
    return [
      for (final line in text.split('\n'))
        if (DateTime.tryParse(line.trim()) case final t?) t.toUtc(),
    ];
  }
}

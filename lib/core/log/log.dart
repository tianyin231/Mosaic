import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

bool _initialized = false;

/// 初始化全局日志。在 `main()` 里最先调用一次，重复调用不会重复注册。
///
/// - 调试版 / profile 版：输出所有级别，显示在 `flutter run` 的终端里
/// - 发布版：只记录 warning 及以上，暂时不输出（写日志文件放到以后的任务里）
///
/// 项目里不用 `print()`，统一用 [appLogger] 创建的 Logger（见 CONVENTIONS.md 第 5 节）。
void setupLogging() {
  if (_initialized) return;
  _initialized = true;
  Logger.root.level = kReleaseMode ? Level.WARNING : Level.ALL;
  Logger.root.onRecord.listen(_printRecord);
}

/// 给某个模块或组件创建日志记录器，比如 `appLogger('music')`。
Logger appLogger(String name) => Logger(name);

void _printRecord(LogRecord record) {
  if (kReleaseMode) return;
  final buffer = StringBuffer(
    '[${record.level.name}] ${record.loggerName}: ${record.message}',
  );
  if (record.error != null) buffer.write('\n  error: ${record.error}');
  if (record.stackTrace != null) buffer.write('\n${record.stackTrace}');
  debugPrint(buffer.toString());
}

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 把条目里的内容放进剪贴板。
///
/// P6-4a 先用普通的剪贴板；P6-5 换成「不进剪贴板历史、不同步到云剪贴板、到时间自动清空」的
/// （PROGRESS 已知问题）。包成 provider：界面只认这一个入口，测试里换成假的。
final entryClipboardProvider = Provider<Future<void> Function(String text)>(
  (ref) =>
      (text) => Clipboard.setData(ClipboardData(text: text)),
);

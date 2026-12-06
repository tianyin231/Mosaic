import 'package:mosaic/core/platform/secure_clipboard.dart';

/// 测试用的安全剪贴板：不碰系统剪贴板，记下复制了什么、要求多久后清空
class FakeSecureClipboard implements SecureClipboard {
  /// 复制过的内容
  final List<String> copied = [];

  /// 每次复制要求的清空时间（null 是不清空），和 [copied] 一一对应
  final List<Duration?> clearAfters = [];

  /// 设成 false 时假装复制不上
  bool succeed = true;

  @override
  Future<bool> copy(String text, {Duration? clearAfter}) async {
    if (!succeed) return false;
    copied.add(text);
    clearAfters.add(clearAfter);
    return true;
  }

  @override
  void dispose() {}
}

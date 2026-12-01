import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/app/plugins/engine/jsf_engine.dart';

/// 脚本插件的 JS 引擎（ADR-0015）。一个插件一个，互相看不到。
///
/// 包在这个小接口后面：以后换引擎只改一个文件（[JsfEngine]）。
abstract interface class JsEngine {
  /// 运行一段代码。[source] 是出错时显示的文件名。
  ///
  /// 出错、卡住（超过 [JsLimits.timeout]）、内存超限时抛出 [JsFailure]
  void run(String code, {required String source});

  /// 释放。释放以后再 [run] 什么也不做
  void dispose();
}

/// 防止插件把 App 卡死、把内存吃光的上限。
abstract final class JsLimits {
  /// 一次运行最多多久（主线程上跑，这段时间界面是停住的）
  static const Duration timeout = Duration(seconds: 1);

  static const int memoryBytes = 64 * 1024 * 1024;

  /// 比 Windows 主线程的栈（1 MB）小，让引擎先发现无限递归，而不是整个 App 崩掉
  static const int stackBytes = 512 * 1024;
}

/// 出了什么事
enum JsFailureKind {
  /// 普通的脚本错误：插件可以继续跑
  script,

  /// 卡住了，被打断：插件要停下来
  hung,

  /// 内存用超了：插件要停下来
  memory,
}

@immutable
class JsFailure implements Exception {
  const JsFailure(this.kind, this.message);

  final JsFailureKind kind;

  /// 给写插件的人看的说明（错误类型、内容、出错的位置）
  final String message;

  /// 插件不能再跑下去了
  bool get fatal => kind != JsFailureKind.script;

  @override
  String toString() => 'JsFailure(${kind.name}): $message';
}

/// 造一个引擎。
///
/// - [onMessage]：JS 里调用 `__mosaicSend(文字)` 时调用，返回文字或 null。**所有接口只走这一个口子**
/// - [onFailure]：异步的错误（Promise 里没接住的、稍后执行时卡住的）
/// - [onConsole]：`console.log` 这些
typedef JsEngineFactory = JsEngine Function({
  required String? Function(String message) onMessage,
  required void Function(JsFailure failure) onFailure,
  required void Function(String text) onConsole,
});

/// 测试里可以换成假的
final jsEngineFactoryProvider = Provider<JsEngineFactory>(
  (ref) => JsfEngine.new,
);

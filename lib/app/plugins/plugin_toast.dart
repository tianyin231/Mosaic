import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/toast.dart';

/// App 最外层导航栈。插件弹轻提示时界面不一定开着（比如从命令面板执行命令），所以用它的 context
final rootNavigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(debugLabel: 'root'),
);

/// 插件的 `mosaic.toast`
final pluginToastProvider = Provider<void Function(String message)>((ref) {
  final key = ref.watch(rootNavigatorKeyProvider);
  return (message) {
    final context = key.currentContext;
    if (context != null) AppToast.show(context, message);
  };
});

/// 插件的 `mosaic.copy`
final pluginCopyProvider = Provider<void Function(String text)>(
  (ref) =>
      (text) => unawaited(Clipboard.setData(ClipboardData(text: text))),
);

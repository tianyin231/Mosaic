import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/tokens/layout.dart';

/// 宽屏两栏时右边显示哪一条（条目 id）；null 是没选。
///
/// 窄的时候用不到：点了推入条目页。离开「密码」再回来、窗口拖窄再拖宽，选的还在。
final vaultSelectionProvider = NotifierProvider<VaultSelection, String?>(
  VaultSelection.new,
);

class VaultSelection extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) => state = id;
}

/// 从外面（命令面板）要打开一条（P6-8）。列表页按自己的宽度处理：两栏时在右边显示，
/// 窄的时候推入条目页；处理完清掉
final vaultOpenRequestProvider = NotifierProvider<VaultOpenRequest, String?>(
  VaultOpenRequest.new,
);

class VaultOpenRequest extends Notifier<String?> {
  @override
  String? build() => null;

  void request(String id) => state = id;

  void clear() => state = null;
}

/// 这么宽的页面分不分两栏（[AppLayout.twoPaneMinWidth]）。列表页、新建页都按它判断
bool isVaultTwoPane(double pageWidth) => pageWidth >= AppLayout.twoPaneMinWidth;

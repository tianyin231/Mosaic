import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_pane.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 一个条目（`/authenticator/entry?id=`）：手机、窄窗口里点了列表推进来的页面。
/// 详情和编辑都在 [EntryPane] 里（宽屏两栏的右边也用它）。
class EntryPage extends ConsumerWidget {
  const EntryPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vault = ref.watch(vaultControllerProvider);
    final value = vault.value;
    if (value != null && value.data == null) {
      return SafeArea(child: VaultProblemView(problem: value.problem));
    }
    if (vault is AsyncError) {
      return const SafeArea(child: VaultProblemView(problem: null));
    }
    if (value == null) return const SizedBox.expand();
    return EntryPane(id: id);
  }
}

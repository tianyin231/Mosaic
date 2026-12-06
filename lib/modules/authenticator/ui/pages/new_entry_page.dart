import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_selection.dart';
import 'package:mosaic/modules/authenticator/ui/vault_routes.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_editor.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 新建（`/authenticator/new`）：和编辑同一个表单。存好后看这一条：
/// 窄的时候换成它的条目页；宽屏两栏时回到列表，右边就是它。
class NewEntryPage extends ConsumerWidget {
  const NewEntryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vault = ref.watch(vaultControllerProvider);
    final value = vault.value;
    if (vault is AsyncError || (value != null && value.data == null)) {
      return SafeArea(child: VaultProblemView(problem: value?.problem));
    }
    if (value == null) return const SizedBox.expand();
    return LayoutBuilder(
      builder: (context, constraints) => EntryEditor(
        initial: null,
        onClose: () => Navigator.of(context).pop(),
        onSaved: (e) {
          ref.read(vaultSelectionProvider.notifier).select(e.id);
          if (isVaultTwoPane(constraints.maxWidth)) {
            Navigator.of(context).pop();
          } else {
            unawaited(
              GoRouter.of(context).pushReplacement(VaultRoutes.entry(e.id)),
            );
          }
        },
      ),
    );
  }
}

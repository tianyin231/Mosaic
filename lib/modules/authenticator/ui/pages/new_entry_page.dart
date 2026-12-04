import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/vault_routes.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/entry_editor.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_problem_view.dart';

/// 新建（`/authenticator/new`）：和编辑同一个表单。存好后换成这一条的详情页。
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
    return EntryEditor(
      initial: null,
      onClose: () => Navigator.of(context).pop(),
      onSaved: (e) => unawaited(
        GoRouter.of(context).pushReplacement(VaultRoutes.entry(e.id)),
      ),
    );
  }
}

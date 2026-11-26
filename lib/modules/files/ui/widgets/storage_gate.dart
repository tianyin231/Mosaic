import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/storage_access.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/ui/controllers/places_providers.dart';

/// 安卓上没有「所有文件访问权限」时，先说明为什么要、给一个「去打开权限」按钮（ADR-0013）。
/// 用户从系统设置回来时重新检查。其他平台直接显示 [child]
class StorageGate extends ConsumerStatefulWidget {
  const StorageGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<StorageGate> createState() => _StorageGateState();
}

class _StorageGateState extends ConsumerState<StorageGate> {
  late final AppLifecycleListener _lifecycle;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(storageAccessStatusProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    final access = ref.read(storageAccessProvider);
    final result = await access.request();
    if (result == StorageAccess.permanentlyDenied) await access.openSettings();
    if (mounted) setState(() => _asked = true);
    ref.invalidate(storageAccessStatusProvider);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(storageAccessStatusProvider).value;
    if (status == null) return const SizedBox.shrink();
    if (status == StorageAccess.granted) return widget.child;
    final l10n = context.l10n;
    return EmptyState(
      icon: AppIcons.lockSimple,
      title: l10n.files_permissionTitle,
      message: _asked
          ? l10n.files_permissionDenied
          : l10n.files_permissionMessage,
      action: AppButton(
        label: l10n.files_permissionGrant,
        icon: AppIcons.arrowSquareOut,
        variant: AppButtonVariant.primary,
        onPressed: () => unawaited(_request()),
      ),
    );
  }
}

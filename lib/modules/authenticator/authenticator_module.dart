import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/core/services/secure/key_store.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';

/// 密码模块（密码 + 两步验证码，docs/modules/authenticator.md，ADR-0021）。
///
/// P6-3 有了保险库（[vaultStore]），界面还是「即将推出」，P6-4 再做。
/// id `authenticator` 是正式的，以后不改（原来叫「验证器」，Phase 6 扩成了密码 + 验证码）。
class AuthenticatorModule extends AppModule {
  /// [keyStore] 只在测试里传（测试环境没有系统安全存储），平时用系统的。
  AuthenticatorModule({this._keyStore});

  final KeyStore? _keyStore;

  // 模块对象本身不变，运行时的东西放在这个盒子里（和音乐模块一样）
  final _Runtime _runtime = _Runtime();

  /// 保险库：初始化以后才有，模块关掉后是 null。
  VaultStore? get vaultStore => _runtime.store;

  @override
  String get id => 'authenticator';

  @override
  String title(BuildContext context) => context.l10n.authenticator_title;

  @override
  String? description(BuildContext context) =>
      context.l10n.authenticator_description;

  @override
  IconData get icon => AppIcons.shieldCheck;

  @override
  IconData get selectedIcon => AppIcons.shieldCheckFill;

  /// 只建好对象，不读文件：读保险库可能遇到「钥匙丢了」这类要专门说明的情况，
  /// 交给页面处理（P6-4），不走外壳的「初始化失败」页面。
  @override
  Future<void> init(ModuleContext context) async {
    _runtime.store = VaultStore(
      dir: context.dataDir,
      keys: _keyStore ?? const SystemKeyStore(),
      log: context.log,
    );
  }

  @override
  Future<void> dispose() async {
    final store = _runtime.store;
    _runtime.store = null;
    await store?.flush();
  }

  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/authenticator',
      builder: (context, state) => const _ComingSoonPage(),
    ),
  ];
}

class _ComingSoonPage extends StatelessWidget {
  const _ComingSoonPage();

  @override
  Widget build(BuildContext context) {
    // SafeArea：手机布局下避开底部的 Dock
    final l10n = context.l10n;
    return SafeArea(
      child: EmptyState(
        icon: AppIcons.shieldCheck,
        title: l10n.common_comingSoon(l10n.authenticator_title),
        message: l10n.authenticator_description,
      ),
    );
  }
}

class _Runtime {
  VaultStore? store;
}

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/core/services/secure/key_store.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/ui/pages/backup_page.dart';
import 'package:mosaic/modules/authenticator/ui/pages/entry_page.dart';
import 'package:mosaic/modules/authenticator/ui/pages/new_entry_page.dart';
import 'package:mosaic/modules/authenticator/ui/pages/trash_page.dart';
import 'package:mosaic/modules/authenticator/ui/pages/vault_page.dart';
import 'package:mosaic/modules/authenticator/ui/vault_commands.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/authenticator_settings_section.dart';
import 'package:mosaic/modules/authenticator/ui/widgets/vault_lock_gate.dart';

/// 密码模块（密码 + 两步验证码，docs/modules/authenticator.md，ADR-0021）。界面上叫「密码」。
///
/// P6-3 保险库（[vaultStore]）；P6-4 列表、详情、编辑、最近删除、生成器、两栏；P6-5 安全的复制；
/// P6-8 命令面板（命令、搜索）；P6-9 访问密码（每个页面套 [VaultLockGate]）。
/// id `authenticator` 是正式的，以后不改（原来叫「验证器」，Phase 6 扩成了密码 + 验证码）。
class AuthenticatorModule extends AppModule implements VaultStoreOwner {
  /// [keyStore] 只在测试里传（测试环境没有系统安全存储），平时用系统的。
  AuthenticatorModule({this._keyStore});

  final KeyStore? _keyStore;

  // 模块对象本身不变，运行时的东西放在这个盒子里（和音乐模块一样）
  final _Runtime _runtime = _Runtime();

  /// 保险库：初始化以后才有，模块关掉后是 null。
  @override
  VaultStore? get vaultStore => _runtime.store;

  @override
  String get id => authenticatorModuleId;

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
  /// 交给页面处理（`VaultProblemView`），不走外壳的「初始化失败」页面。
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

  /// 地址（模块说明第 3 节）：列表 `/authenticator`，下面是条目 `entry?id=`、新建 `new`、最近删除 `trash`、
  /// 导入导出 `backup`。每个页面都套着访问密码的门（[VaultLockGate]，P6-9），新加页面也要套
  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/authenticator',
      builder: (context, state) => const VaultLockGate(child: VaultPage()),
      routes: [
        GoRoute(
          path: 'entry',
          builder: (context, state) => VaultLockGate(
            child: EntryPage(id: state.uri.queryParameters['id'] ?? ''),
          ),
        ),
        GoRoute(
          path: 'new',
          builder: (context, state) =>
              const VaultLockGate(child: NewEntryPage()),
        ),
        GoRoute(
          path: 'trash',
          builder: (context, state) => const VaultLockGate(child: TrashPage()),
        ),
        GoRoute(
          path: 'backup',
          builder: (context, state) => const VaultLockGate(child: BackupPage()),
        ),
      ],
    ),
  ];

  /// 「新建密码」「生成一个密码」（P6-8）
  @override
  List<AppCommand> commands(BuildContext context) => vaultCommands(context);

  /// 命令面板里搜条目：打开、复制密码、复制验证码（P6-8）
  @override
  bool get searchable => true;

  @override
  Future<List<SearchResult>> search(BuildContext context, String query) =>
      searchVault(context, query);

  /// 复制后多久清空剪贴板（P6-5）；访问密码（P6-9）
  @override
  Widget? buildSettingsSection(BuildContext context) =>
      const AuthenticatorSettingsSection();
}

class _Runtime {
  VaultStore? store;
}

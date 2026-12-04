import 'package:mosaic/modules/authenticator/data/vault_store.dart';

/// 密码模块的 id（定下来就不改；原来叫「验证器」，界面上的名字改了，id 不改）
const authenticatorModuleId = 'authenticator';

/// 持有保险库的东西（就是 AuthenticatorModule）。页面和控制器通过它拿到初始化时建好的保险库，
/// 这样 ui 不用 import 模块入口文件（和音乐的 MusicLibraryOwner 一样）。
abstract interface class VaultStoreOwner {
  /// 模块初始化之后才有；关掉模块后又变回 null
  VaultStore? get vaultStore;
}

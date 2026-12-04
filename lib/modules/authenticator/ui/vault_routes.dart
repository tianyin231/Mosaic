/// 密码模块的地址（模块说明第 3 节）。
abstract final class VaultRoutes {
  static const home = '/authenticator';
  static const create = '/authenticator/new';
  static const trash = '/authenticator/trash';

  /// 一个条目（id 是 UUID，不是敏感内容）
  static String entry(String id) =>
      '/authenticator/entry?id=${Uri.encodeQueryComponent(id)}';
}

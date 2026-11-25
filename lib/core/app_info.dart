/// App 的名字和版本号。
///
/// 版本号要和 pubspec.yaml 里的 `version`（`+` 前面的部分）一致，test/core/app_info_test.dart 会检查。
/// 用常量而不是运行时去读，省掉一个依赖（package_info_plus）。
abstract final class AppInfo {
  static const String name = 'Mosaic';
  static const String version = '0.2.0';
}

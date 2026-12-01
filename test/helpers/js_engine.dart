import 'package:mosaic/app/plugins/engine/jsf_engine.dart';

/// 这个环境能不能跑 JS 引擎。
///
/// AI 端由 `tools/dev/check.sh` 编好库（`JSF_LIBRARY_PATH`）；在 Windows 上直接跑 `flutter test` 时没有库，
/// 用到引擎的测试跳过（传给 `skip:`，能跑时是 null）
final String? skipWithoutJsEngine = () {
  try {
    JsfEngine(
      onMessage: (_) => null,
      onFailure: (_) {},
      onConsole: (_) {},
    ).dispose();
    return null;
  } on Object catch (e) {
    return '没有 JS 引擎的库（$e）';
  }
}();

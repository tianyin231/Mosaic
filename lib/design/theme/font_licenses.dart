import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 把打包进 App 的字体和数据的许可证登记到 Flutter 的许可证列表里，「关于」页的开源许可里能看到。
///
/// - Inter：SIL Open Font License 1.1
/// - Phosphor 图标：MIT
/// - Unicode Unihan 数据（拼音对照表 `core/utils/pinyin_data.dart`）：Unicode License V3
///
/// 都可以免费随 App 发布，但要附上许可证原文。
/// 在 `main()` 里调用一次；许可证文件只在用户打开许可证页面时才读取。
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    final inter = await rootBundle.loadString('assets/fonts/inter/OFL.txt');
    yield LicenseEntryWithLineBreaks(const <String>['Inter'], inter);
    final phosphor = await rootBundle.loadString(
      'assets/fonts/phosphor/LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks(const <String>[
      'Phosphor Icons',
    ], phosphor);
    final unicode = await rootBundle.loadString('assets/licenses/unicode.txt');
    yield LicenseEntryWithLineBreaks(const <String>[
      'Unicode Unihan 数据（拼音）',
    ], unicode);
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/design/theme/font_licenses.dart';

void main() {
  setupLogging();
  registerFontLicenses();
  runApp(const ProviderScope(child: MosaicApp()));
}

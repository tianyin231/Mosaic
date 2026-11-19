import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/core/log/log.dart';

void main() {
  setupLogging();
  runApp(const ProviderScope(child: MosaicApp()));
}

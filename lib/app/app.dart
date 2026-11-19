import 'package:material_ui/material_ui.dart';

/// Mosaic 的根组件。
///
/// Phase 0 只是一个占位外壳，用来确认项目能在各个平台上跑起来。
/// Phase 1 会接入设计系统的主题（P1-2）、响应式外壳（P1-5）和模块注册表（P1-4）。
class MosaicApp extends StatelessWidget {
  const MosaicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mosaic',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      // 设计系统（P1-2）完成前的临时主题：只关掉 Material 水波纹
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        splashFactory: NoSplash.splashFactory,
      ),
      home: const _PlaceholderPage(),
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Mosaic')));
  }
}

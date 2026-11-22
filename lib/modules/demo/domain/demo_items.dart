import 'package:mosaic/core/utils/search_match.dart';

/// 示例模块的 id（[DemoModule] 和页面、控制器共用）
const String demoModuleId = 'demo';

/// 条目详情页的地址
String demoItemPath(String itemId) => '/demo/item/$itemId';

/// 一个示例条目：模拟「模块里能被搜到的内容」（以后是歌曲、文件……）。
class DemoItem {
  const DemoItem({
    required this.id,
    required this.name,
    required this.note,
    this.keywords = const [],
  });

  final String id;
  final String name;
  final String note;
  final List<String> keywords;
}

/// 写死的示例条目。名字和说明算「内容」（像歌名、文件名），不放进文案文件
const List<DemoItem> demoItems = [
  DemoItem(id: 'mosaic', name: '马赛克', note: '这个 App 的名字', keywords: ['mosaic']),
  DemoItem(
    id: 'glass',
    name: '毛玻璃',
    note: '浮层的半透明材质',
    keywords: ['glass', 'blur'],
  ),
  DemoItem(id: 'dock', name: '程序坞', note: '窄窗口和手机上的底部导航', keywords: ['dock']),
  DemoItem(id: 'sidebar', name: '侧栏', note: '宽窗口左边的导航', keywords: ['sidebar']),
  DemoItem(
    id: 'palette',
    name: '命令面板',
    note: 'Ctrl+K 打开，能搜命令和模块内容',
    keywords: ['command', 'palette'],
  ),
  DemoItem(
    id: 'widget',
    name: '首页小组件',
    note: '模块放到首页的小卡片',
    keywords: ['widget', 'home'],
  ),
];

/// 按 id 找条目，找不到返回 null
DemoItem? demoItemById(String id) {
  for (final item in demoItems) {
    if (item.id == id) return item;
  }
  return null;
}

/// 搜示例条目：规则同命令面板（`matchScore`），分数小的在前，最多 [limit] 条
List<DemoItem> searchDemoItems(String query, {int limit = 5}) {
  final scored = <(int, int, DemoItem)>[];
  for (var i = 0; i < demoItems.length; i++) {
    final item = demoItems[i];
    final score = matchScore(query, item.name, [...item.keywords, item.note]);
    if (score != null) scored.add((score, i, item));
  }
  // 分数一样时保持原来的顺序
  scored.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return [for (final (_, _, item) in scored.take(limit)) item];
}

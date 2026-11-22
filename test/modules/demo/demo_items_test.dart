import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/demo/domain/demo_items.dart';

void main() {
  test('条目 id 不重复', () {
    final ids = demoItems.map((e) => e.id).toSet();
    expect(ids.length, demoItems.length);
  });

  test('按名字、关键词、说明都能搜到；名字开头的排前面', () {
    expect(searchDemoItems('毛玻璃').map((e) => e.id), ['glass']);
    expect(searchDemoItems('BLUR').map((e) => e.id), ['glass']);
    expect(searchDemoItems('Ctrl').map((e) => e.id), ['palette']);
    // 两条都只在说明里有「导航」：分数一样，保持原来的顺序
    expect(searchDemoItems('导航').map((e) => e.id), ['dock', 'sidebar']);
    expect(searchDemoItems('不存在'), isEmpty);
  });

  test('最多返回 limit 条', () {
    expect(searchDemoItems('', limit: 3), hasLength(3));
  });

  test('按 id 找条目', () {
    expect(demoItemById('dock')?.name, '程序坞');
    expect(demoItemById('nope'), isNull);
    expect(demoItemPath('dock'), '/demo/item/dock');
  });
}

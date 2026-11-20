import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';

void main() {
  late MemoryKeyValueStore store;
  late SettingsService service;

  setUp(() {
    store = MemoryKeyValueStore();
    service = SettingsService(store);
  });

  test('写入时自动加上命名空间前缀', () async {
    await service.scope('music').setBool('shuffle', true);
    expect(store.keys, {'music.shuffle'});
    expect(service.scope('music').getBool('shuffle'), isTrue);
  });

  test('不同命名空间互不影响', () async {
    await service.scope('music').setString('sort', 'title');
    await service.scope('video').setString('sort', 'date');
    expect(service.scope('music').getString('sort'), 'title');
    expect(service.scope('video').getString('sort'), 'date');
    expect(service.scope('music').keys, {'sort'});
  });

  test('五种类型都能读写，类型对不上时返回 null 而不是报错', () async {
    final s = service.scope('demo');
    await s.setString('a', 'x');
    await s.setBool('b', true);
    await s.setInt('c', 3);
    await s.setDouble('d', 0.5);
    await s.setStringList('e', ['1', '2']);
    expect(
      [s.getString('a'), s.getBool('b'), s.getInt('c'), s.getDouble('d')],
      ['x', true, 3, 0.5],
    );
    expect(s.getStringList('e'), ['1', '2']);
    expect(s.getInt('a'), isNull);
    expect(s.getStringList('a'), isNull);
    expect(s.getString('missing'), isNull);
  });

  test('删除', () async {
    final s = service.scope('demo');
    await s.setInt('n', 1);
    await s.remove('n');
    expect(s.getInt('n'), isNull);
  });

  test('命名空间格式不对时报错', () {
    expect(() => service.scope('Music'), throwsArgumentError);
    expect(() => service.scope('a.b'), throwsArgumentError);
    expect(() => service.scope(''), throwsArgumentError);
  });

  test('内存存储不接受不支持的类型，读到的列表是副本', () async {
    expect(() => store.set('x', DateTime(2026)), throwsArgumentError);
    final list = ['a'];
    await store.set('l', list);
    list.add('b');
    expect(store.get('l'), ['a']);
  });
}

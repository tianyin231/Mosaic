import 'dart:io';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/files/data/text_document.dart';

void main() {
  test('切行：\\r\\n 不算进行里；最后的换行后面是一个空行；中文算两格宽', () {
    final doc = TextDocuments.fromText(
      'ab\r\n你好\n',
      path: 'a.txt',
      highlight: false,
      dark: false,
    );
    expect(doc.lineCount, 3);
    expect([doc.line(0), doc.line(1), doc.line(2)], ['ab', '你好', '']);
    expect(doc.maxColumns, 4);
    expect(doc.runs, isEmpty);
    expect(doc.language, isNull);
  });

  test('代码按扩展名找语言，每行有上色的片段', () {
    final doc = TextDocuments.fromText(
      'void main() {\n  // 注释\n}\n',
      path: 'main.dart',
      highlight: true,
      dark: true,
    );
    expect(doc.language, 'dart');
    expect(doc.runs, hasLength(doc.lineCount));
    // 第二行的注释有颜色（和正文不一样）
    final runs = doc.runs[1];
    final colored = [
      for (var k = 0; k < runs.length; k += 3)
        if (doc.styles[runs[k + 2]].color != null)
          doc.text.substring(runs[k], runs[k + 1]),
    ];
    expect(colored.join(), contains('// 注释'));
  });

  test('读文件：GBK 文本、二进制、读不到', () {
    final tmp = Directory.systemTemp.createTempSync('mosaic_text_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final gbkFile = File('${tmp.path}/旧.txt')
      ..writeAsBytesSync(gbk.encode('月亮代表我的心'));
    final bin = File('${tmp.path}/a.bin')..writeAsBytesSync([1, 2, 0, 3]);

    final doc = TextDocuments.loadSync(
      gbkFile.path,
      highlight: false,
      dark: false,
    );
    expect((doc as TextDocument).line(0), '月亮代表我的心');
    expect(doc.truncated, isFalse);
    expect(
      TextDocuments.loadSync(bin.path, highlight: false, dark: false),
      TextLoadError.binary,
    );
    expect(
      TextDocuments.loadSync(
        '${tmp.path}/没有.txt',
        highlight: false,
        dark: false,
      ),
      TextLoadError.unreadable,
    );
  });
}

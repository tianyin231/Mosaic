import 'package:flutter/foundation.dart';

import 'package:mosaic/core/utils/pinyin.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_kind.dart';

enum FileSortBy { name, modified, size, type }

@immutable
class FileSort {
  const FileSort(this.by, {this.descending = false});

  static const byName = FileSort(FileSortBy.name);

  final FileSortBy by;
  final bool descending;

  FileSort copyWith({FileSortBy? by, bool? descending}) =>
      FileSort(by ?? this.by, descending: descending ?? this.descending);

  @override
  bool operator ==(Object other) =>
      other is FileSort && other.by == by && other.descending == descending;

  @override
  int get hashCode => Object.hash(by, descending);
}

/// 排好序的新列表：**文件夹永远在前**，然后按 [sort] 排；相同时按名字。
///
/// 名字：中文按拼音，数字按大小（`2.txt` 在 `10.txt` 前面），不分大小写。
/// 降序只反转「按什么排」那一步，文件夹仍然在前。
List<FileEntry> sortEntries(List<FileEntry> entries, FileSort sort) {
  final keys = <String, String>{
    for (final e in entries) e.path: nameSortKey(e.name),
  };
  int byName(FileEntry a, FileEntry b) =>
      naturalCompare(keys[a.path]!, keys[b.path]!);
  int primary(FileEntry a, FileEntry b) => switch (sort.by) {
    FileSortBy.name => 0,
    FileSortBy.modified => a.modifiedMs.compareTo(b.modifiedMs),
    FileSortBy.size => a.size.compareTo(b.size),
    FileSortBy.type => extensionOf(a.name).compareTo(extensionOf(b.name)),
  };
  final sign = sort.descending ? -1 : 1;
  return [...entries]..sort((a, b) {
    if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
    final p = primary(a, b);
    if (p != 0) return p * sign;
    final n = byName(a, b);
    return sort.by == FileSortBy.name ? n * sign : n;
  });
}

/// 名字的排序键：汉字换成拼音，小写。和曲库不同，数字和符号开头的不挪到最后（和资源管理器一样）
String nameSortKey(String name) => sortKeyOf(name).substring(1);

/// 「自然排序」：连续的数字按数值比，其他按字符比。
int naturalCompare(String a, String b) {
  var i = 0;
  var j = 0;
  while (i < a.length && j < b.length) {
    final ca = a.codeUnitAt(i);
    final cb = b.codeUnitAt(j);
    if (_isDigit(ca) && _isDigit(cb)) {
      final ei = _digitsEnd(a, i);
      final ej = _digitsEnd(b, j);
      final c = _compareNumber(a.substring(i, ei), b.substring(j, ej));
      if (c != 0) return c;
      i = ei;
      j = ej;
      continue;
    }
    if (ca != cb) return ca.compareTo(cb);
    i++;
    j++;
  }
  return (a.length - i).compareTo(b.length - j);
}

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

int _digitsEnd(String s, int from) {
  var k = from;
  while (k < s.length && _isDigit(s.codeUnitAt(k))) {
    k++;
  }
  return k;
}

/// 不转成 int（可能很长）：去掉前导 0 后先比长度再比字符；数值相同时前导 0 少的在前
int _compareNumber(String x, String y) {
  final tx = x.replaceFirst(RegExp('^0+'), '');
  final ty = y.replaceFirst(RegExp('^0+'), '');
  if (tx.length != ty.length) return tx.length.compareTo(ty.length);
  final c = tx.compareTo(ty);
  if (c != 0) return c;
  return x.length.compareTo(y.length);
}

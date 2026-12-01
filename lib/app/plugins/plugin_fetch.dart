import 'dart:convert';
import 'dart:io' hide BytesBuilder;
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 读取一个网址的内容。出错时抛出的文字会原样交给插件的脚本
typedef PluginFetcher = Future<String> Function(Uri uri);

/// 测试里换成假的（测试环境不联网）
final pluginFetcherProvider = Provider<PluginFetcher>((ref) => fetchText);

/// 连接、整个请求最多多久，内容最多多大
const Duration _connectTimeout = Duration(seconds: 10);
const Duration _totalTimeout = Duration(seconds: 30);
const int _maxBytes = 5 * 1024 * 1024;

/// `mosaic.fetch`：只有 GET，拿文字（UTF-8）
Future<String> fetchText(Uri uri) async {
  final client = HttpClient()..connectionTimeout = _connectTimeout;
  try {
    return await _get(client, uri).timeout(_totalTimeout);
  } finally {
    client.close(force: true);
  }
}

Future<String> _get(HttpClient client, Uri uri) async {
  final response = await (await client.getUrl(uri)).close();
  if (response.statusCode >= 400) {
    throw HttpException('HTTP ${response.statusCode}');
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in response) {
    bytes.add(chunk);
    if (bytes.length > _maxBytes) {
      throw const HttpException('内容太大（最多 5 MB）');
    }
  }
  return utf8.decode(bytes.takeBytes(), allowMalformed: true);
}

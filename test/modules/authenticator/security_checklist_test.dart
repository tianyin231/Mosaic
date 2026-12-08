import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';

import '../../helpers/io_harness.dart';
import 'ui/vault_harness.dart';

// 走一遍时用到的明文：哪里都不能留下（内存和安全剪贴板除外）
const _seedPassword = 'seed-pass 种子密码';
const _seedSecret = 'JBSWY3DPEHPK3PXP';
const _pin = 'pin-86420';
const _notes = '恢复码 rc-7531-9753';
const _typedPassword = 'typed-pass 新建的';
const _typedSecret = 'GEZDGNBVGY3TQOJQ';
const _backupPassword = 'backup-pass 备份';
const _accessPassword = 'access 访问 2468';

String _code(String secret) =>
    totpCode(OtpParams(secret: secret), vaultTestNow);

// 1280 宽是两栏；窄窗口走「推入条目页、整页新建」这条路（和 ui/vault_ui_test 一样）
const _narrow = Size(700, 900);

/// 安全自查清单（P6-10，`docs/modules/authenticator.md` 第 10 节）里能自动检查的几条。
/// 别的几条由各自的测试管着（清单旁边写了是哪个）。
void main() {
  group('明文只在内存里（第 1、2、8 条）', () {
    late VaultHarness h;
    late List<LogRecord> logs;
    late StreamSubscription<LogRecord> logSub;

    setUp(() {
      h = VaultHarness();
      logs = [];
      Logger.root.level = Level.ALL;
      logSub = Logger.root.onRecord.listen(logs.add);
    });

    tearDown(() => logSub.cancel());

    final needles = {
      '条目的密码': _seedPassword,
      '验证码密钥': _seedSecret,
      '自定义字段': _pin,
      '备注': _notes,
      '新建时打的密码': _typedPassword,
      '新建时粘贴的密钥': _typedSecret,
      '验证码': _code(_seedSecret),
      '新建条目的验证码': _code(_typedSecret),
      '备份密码': _backupPassword,
      '访问密码': _accessPassword,
    };

    void expectNoSecrets(String where, String text) {
      for (final MapEntry(:key, :value) in needles.entries) {
        expect(text, isNot(contains(value)), reason: '$where 里出现了$key');
      }
    }

    testWidgets('看、复制、新建、导出备份、设访问密码、上锁再解锁以后：'
        '设置、数据目录、系统安全存储、导出的备份、日志里都没有明文', (tester) async {
      final c = await h.pumpApp(
        tester,
        size: _narrow,
        seed: VaultData(
          entries: [
            testEntry('a', title: 'Email').copyWith(
              username: 'me@example.com',
              password: _seedPassword,
              otp: OtpParams(secret: _seedSecret),
              notes: _notes,
              fields: [
                const VaultField(
                  id: 'f1',
                  label: 'PIN',
                  value: _pin,
                  hidden: true,
                ),
              ],
            ),
          ],
        ),
      );
      final router = c.read(routerProvider);

      // 看一条、复制密码和验证码
      await tapText(tester, 'Email');
      await tapTooltip(tester, '复制密码');
      await tapTooltip(tester, '复制验证码');
      expect(h.copied, [_seedPassword, _code(_seedSecret)]);
      await letToastsGo(tester);

      // 新建一条：粘贴验证链接、打密码
      router.go('/authenticator/new');
      await settleIo(tester);
      await tapText(tester, '添加验证码');
      await typeInto(
        tester,
        vaultField('粘贴密钥，或 otpauth:// 开头的验证链接'),
        'otpauth://totp/GitLab:me?secret=$_typedSecret&issuer=GitLab',
      );
      await settleIo(tester);
      await typeInto(tester, vaultField('密码'), _typedPassword);
      await tapText(tester, '完成');
      expect(vaultData(c).active.map((e) => e.password).toSet(), {
        _seedPassword,
        _typedPassword,
      });

      // 导出 Mosaic 加密备份
      router.go('/authenticator/backup');
      await settleIo(tester);
      await tapFinder(tester, find.text('导出…').first);
      await typeInto(tester, vaultField('备份密码'), _backupPassword);
      await typeInto(tester, vaultField('再输一遍'), _backupPassword);
      await tapText(tester, '导出');
      await waitFor(tester, find.textContaining('已导出'));
      await letToastsGo(tester);

      // 设访问密码，上锁，在锁屏上输入解锁
      final lock = c.read(vaultLockProvider.notifier);
      await lock.setPassword(_accessPassword);
      lock.lock();
      await tester.pumpAndSettle();
      await typeInto(tester, vaultField('访问密码'), _accessPassword);
      await tapText(tester, '解锁');
      expect(c.read(vaultLockProvider).value!.locked, isFalse);
      await settleIo(tester);

      // 设置（shared_preferences）：只有开关、数字
      final kv = c.read(keyValueStoreProvider);
      expect(kv.keys, isNotEmpty); // 至少记了「上次备份」
      for (final key in kv.keys) {
        expectNoSecrets('设置「$key」', '$key=${kv.get(key)}');
      }

      // App 的数据目录：文件名和内容（保险库、上一版都是加密的）
      final root = c.read(appPathsProvider).root;
      final files = root.listSync(recursive: true).whereType<File>().toList();
      expect(files.map((f) => f.uri.pathSegments.last), contains('vault.bin'));
      for (final f in files) {
        expectNoSecrets(f.path, f.path);
        expectNoSecrets(
          f.path,
          utf8.decode(f.readAsBytesSync(), allowMalformed: true),
        );
      }

      // 系统安全存储：只有保险库的钥匙和访问密码的校验值
      expect(h.keys.values.keys.toSet(), {
        VaultStore.keyName,
        VaultStore.accessPasswordKeyName,
      });
      for (final MapEntry(:key, :value) in h.keys.values.entries) {
        expectNoSecrets(
          '系统安全存储「$key」',
          utf8.decode(value, allowMalformed: true),
        );
      }

      // 导出的备份是加密的
      final (name, bytes) = h.files.saved.single;
      expectNoSecrets('备份文件名', name);
      expectNoSecrets('导出的备份', utf8.decode(bytes, allowMalformed: true));

      // 日志：消息和附带的错误
      expect(logs, isNotEmpty);
      for (final r in logs) {
        expectNoSecrets('日志「${r.loggerName}」', '${r.message} ${r.error}');
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });

  group('模块不联网、别人碰不到（第 6、7 条）', () {
    final closure = _importClosure('lib/modules/authenticator');

    test('密码模块和它用到的文件只用这些包；新加包要先在这里确认不联网', () {
      final used = <String>{};
      for (final file in closure) {
        for (final uri in _imports(file)) {
          if (!uri.startsWith('package:mosaic/') && uri.contains(':')) {
            used.add(uri.split('/').first);
          }
        }
      }
      expect(
        used.difference(_packagesWithoutNetwork),
        isEmpty,
        reason:
            '密码模块用到了没确认过的包：确认它不联网后加进 _packagesWithoutNetwork'
            '（模块说明第 10 节「模块里没有任何联网的代码」）',
      );
      // 列表里没用到的也删掉，免得以后放过
      expect(_packagesWithoutNetwork.difference(used), isEmpty);
    });

    test('密码模块和它用到的文件里没有联网的接口（dart:io 的 HttpClient、Socket……）', () {
      final hits = <String>[];
      for (final file in closure) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].trimLeft().startsWith('//')) continue;
          if (_networkApi.hasMatch(lines[i])) {
            hits.add('${file.path}:${i + 1}  ${lines[i].trim()}');
          }
        }
      }
      expect(hits, isEmpty, reason: '密码模块不联网：\n${hits.join('\n')}');
      expect(closure.length, greaterThan(50)); // 真的找到了 import 的文件
    });

    test('只有 App 的模块清单 import 密码模块（脚本插件的接口、别的模块都碰不到）', () {
      final importers = <String>[];
      for (final file in _dartFiles('lib')) {
        final path = file.path.replaceAll(r'\', '/');
        if (path.startsWith('lib/modules/authenticator/')) continue;
        if (_imports(file).any((u) => u.contains('modules/authenticator/'))) {
          importers.add(path);
        }
      }
      expect(importers, ['lib/app/module_list.dart']);
    });
  });

  test('安卓：保险库和安全存储的文件不进系统备份、换机迁移（第 9 条）', () {
    // 安卓上 App 的数据目录（path_provider 的 getApplicationSupportDirectory）就是备份规则里的
    // domain="file"（Context.getFilesDir），保险库在它下面的 modules/authenticator/
    final paths = AppPaths(Directory('/root'));
    expect(
      paths.moduleDir(authenticatorModuleId).path,
      '/root/modules/authenticator/',
    );

    const dir = 'android/app/src/main/res/xml';
    final extraction = File('$dir/data_extraction_rules.xml')
        .readAsStringSync();
    final legacy = File('$dir/backup_rules.xml').readAsStringSync();
    final sections = {
      '安卓 12 起的云备份': _section(extraction, 'cloud-backup'),
      '安卓 12 起的换机迁移': _section(extraction, 'device-transfer'),
      '安卓 11 及以下的备份': _section(legacy, 'full-backup-content'),
    };
    for (final MapEntry(key: where, value: xml) in sections.entries) {
      for (final (domain, path) in _mustExclude) {
        expect(
          xml,
          contains('<exclude domain="$domain" path="$path" />'),
          reason: '$where没有排除 $path',
        );
      }
    }

    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
  });
}

/// 确认过不联网的包（2026-12-07，P6-10）。`dart:io` 能联网，所以另外查有没有用 [_networkApi]
const _packagesWithoutNetwork = {
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:io',
  'dart:isolate',
  'dart:math',
  'dart:typed_data',
  'dart:ui',
  'package:camera',
  'package:crypto',
  'package:cryptography',
  'package:file_picker',
  'package:flutter',
  'package:flutter_localizations',
  'package:flutter_riverpod',
  'package:flutter_secure_storage',
  'package:go_router',
  'package:intl',
  'package:logging',
  'package:material_ui',
  'package:path_provider',
  'package:permission_handler',
  'package:shared_preferences',
  'package:uuid',
  'package:zxing2',
};

final _networkApi = RegExp(
  r'\b(HttpClient|HttpServer|WebSocket|Socket|RawSocket|SecureSocket|'
  r'RawSecureSocket|ServerSocket|RawServerSocket|RawDatagramSocket|'
  r'InternetAddress|NetworkInterface|NetworkImage|launchUrl|launchUrlString|'
  r'canLaunchUrl)\b|Image\.network',
);

/// 安卓备份规则里必须排除的（ADR-0022：flutter_secure_storage 11.2.0 自己的几个文件）
const _mustExclude = [
  ('file', 'modules/authenticator'),
  ('sharedpref', 'FlutterSecureStorage.xml'),
  ('sharedpref', 'FlutterSecureKeyStorage.xml'),
  ('sharedpref', 'FlutterSecureStorageConfiguration.xml'),
  ('sharedpref', 'FlutterSecureStorageConfiguration:FlutterSecureStorage.xml'),
];

String _section(String xml, String tag) {
  final match = RegExp('<$tag>(.*?)</$tag>', dotAll: true).firstMatch(xml);
  expect(match, isNotNull, reason: '没有 <$tag>');
  return match!.group(1)!;
}

List<File> _dartFiles(String dir) =>
    Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

final _directive = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');

Iterable<String> _imports(File file) sync* {
  for (final line in file.readAsLinesSync()) {
    final m = _directive.firstMatch(line);
    if (m != null) yield m.group(1)!;
  }
}

/// [dir] 下的 Dart 文件，加上它们（一层层）import 的本项目文件
List<File> _importClosure(String dir) {
  final seen = <String>{};
  final pending = _dartFiles(dir).map((f) => f.path).toList();
  while (pending.isNotEmpty) {
    final path = pending.removeLast().replaceAll(r'\', '/');
    if (!seen.add(path)) continue;
    for (final uri in _imports(File(path))) {
      if (uri.startsWith('package:mosaic/')) {
        pending.add('lib/${uri.substring('package:mosaic/'.length)}');
      } else if (!uri.contains(':')) {
        pending.add(File(path).parent.uri.resolve(uri).toFilePath());
      }
    }
  }
  return [for (final p in seen) File(p)];
}

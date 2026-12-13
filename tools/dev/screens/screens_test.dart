// 截图工具（AI 用来看界面）：在测试环境里启动整个 App，塞一些示例数据，
// 把各个页面画出来存成 PNG。不是测试，不进 `flutter test` 的全量（不在 test/ 下）。
//
// 用法：bash tools/dev/screens.sh [名字里包含的词]   → 截图在 ~/.cache/mosaic-screens/
//
// 字体：Inter、Phosphor 从 assets 读；中文用系统的思源黑体（screens.sh 从 .ttc 里取出来），
// 注册成「Microsoft YaHei UI」这个名字，和 Windows 上一样走第一个兜底字体。
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/commands/command_palette.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/app/plugins/plugin_store.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/audio_access.dart';
import 'package:mosaic/core/platform/clipboard_image.dart';
import 'package:mosaic/core/platform/qr_camera.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/core/platform/secure_clipboard.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/authenticator/data/backup_files.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';
import 'package:mosaic/modules/files/files_module.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/controllers/folder_providers.dart';
import 'package:mosaic/modules/files/data/directory_lister.dart';
import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/core/platform/storage_access.dart';
import 'package:mosaic/core/platform/file_launcher.dart';
import 'package:mosaic/modules/home/home_module.dart';
import 'package:mosaic/modules/music/data/library_scanner.dart';
import 'package:mosaic/modules/music/data/tag_reader.dart';
import 'package:mosaic/modules/music/music_module.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/playlist_providers.dart';
import 'package:mosaic/modules/music/ui/music_routes.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_page.dart';
import 'package:mosaic/modules/music/ui/pages/now_playing_route.dart';
import 'package:mosaic/modules/music/ui/widgets/player_bar.dart';
import 'package:mosaic/modules/music/ui/widgets/queue_view.dart';
import 'package:mosaic/modules/settings/data/plugin_picker.dart';
import 'package:mosaic/modules/settings/settings_module.dart';
import 'package:mosaic/modules/settings/ui/pages/settings_page.dart';

import '../../../test/helpers/app_harness.dart';
import '../../../test/helpers/fake_media.dart';
import '../../../test/helpers/fake_secure_clipboard.dart';
import '../../../test/helpers/memory_key_store.dart';
import '../../../test/helpers/plugins.dart';
import '../../../test/modules/authenticator/ui/vault_harness.dart';
import '../../../test/modules/music/music_test_helpers.dart';

final _out = Directory(
  Platform.environment['SCREENS_OUT'] ??
      '${Platform.environment['HOME']}/.cache/mosaic-screens',
);
final _fonts = Platform.environment['SCREENS_FONTS'] ?? '';
final _only = Platform.environment['SCREENS_ONLY'] ?? '';

final _now = DateTime.utc(2026, 12, 8, 9, 30, 12);

Future<void> _loadFonts() async {
  Future<ByteData> file(String p) async =>
      ByteData.sublistView(await File(p).readAsBytes());
  final inter = FontLoader('Inter');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    inter.addFont(file('assets/fonts/inter/Inter-$w.ttf'));
  }
  await inter.load();
  await (FontLoader(
    'Phosphor',
  )..addFont(file('assets/fonts/phosphor/Phosphor.ttf'))).load();
  await (FontLoader(
    'PhosphorFill',
  )..addFont(file('assets/fonts/phosphor/Phosphor-Fill.ttf'))).load();
  final cjk = FontLoader('Microsoft YaHei UI');
  cjk.addFont(file('$_fonts/NotoSansSC-Regular.otf'));
  cjk.addFont(file('$_fonts/NotoSansSC-Bold.otf'));
  await cjk.load();
  const mono = '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf';
  if (File(mono).existsSync()) {
    await (FontLoader(AppTypography.monoFamily)..addFont(file(mono))).load();
  }
}

/// 截图里装好的脚本插件（docs/plugins/examples/ 下的例子）
const _scriptPlugin = 'wordcount';

/// 代码预览用的示例（几十行，看得出高亮、行号）
const _sampleDart = r'''
import 'dart:math';

/// 一个简单的计数器
class Counter {
  Counter([this.value = 0]);

  int value;

  void increment() => value++;

  /// 随机加 1 到 [max]
  int roll(Random random, {int max = 6}) {
    final n = random.nextInt(max) + 1;
    value += n;
    return n;
  }

  @override
  String toString() => 'Counter($value)';
}

void main() {
  final counter = Counter();
  final random = Random(42);
  for (var i = 0; i < 3; i++) {
    counter.increment();
    final n = counter.roll(random);
    print('第 ${i + 1} 次：+$n → $counter');
  }
  const names = ['音乐', '文件', '密码'];
  print(names.join(' · '));
}
''';

/// 一张渐变的封面
Future<Uint8List> _cover(int seed) async {
  const palettes = [
    [Color(0xFFFF8A65), Color(0xFF6A1B9A)],
    [Color(0xFF4FC3F7), Color(0xFF1A237E)],
    [Color(0xFFAED581), Color(0xFF00695C)],
    [Color(0xFFFFD54F), Color(0xFFD84315)],
    [Color(0xFFF48FB1), Color(0xFF283593)],
  ];
  final colors = palettes[seed % palettes.length];
  const s = 400.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, s, s),
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(s, s), colors),
  );
  canvas.drawCircle(
    const Offset(s * 0.7, s * 0.35),
    s * 0.22,
    Paint()..color = const Color(0x40FFFFFF),
  );
  final image = await recorder.endRecording().toImage(s.toInt(), s.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

const _tracks = [
  ('晚风停靠', '林间信号', '海岸线', 232000),
  ('退潮以后', '林间信号', '海岸线', 251000),
  ('灯塔', '林间信号', '海岸线', 198000),
  ('夏夜漫游', '林间信号', '海岸线', 274000),
  ('Midnight Drive', 'Neon Coast', 'Afterglow', 213000),
  ('City Lights', 'Neon Coast', 'Afterglow', 241000),
  ('Slow Motion', 'Neon Coast', 'Afterglow', 189000),
  ('雨落青石', '山河故人', '旧时光', 305000),
  ('纸短情长', '山河故人', '旧时光', 222000),
  ('北方的雪', '山河故人', '旧时光', 267000),
  ('Morning Tea', 'Paper Kites', 'Quiet Room', 176000),
  ('Window Seat', 'Paper Kites', 'Quiet Room', 203000),
];

class _Granted implements AudioAccessService {
  @override
  Future<AudioAccess> request() async => AudioAccess.granted;

  @override
  Future<bool> openSettings() async => true;
}

class _Places implements FilePlacesService {
  _Places(this.root);

  final String root;

  @override
  String? get browseBase => null;

  @override
  Future<List<FilePlace>> folders() async => [
    FilePlace(PlaceKind.documents, '$root/文档'),
    FilePlace(PlaceKind.downloads, '$root/下载'),
    FilePlace(PlaceKind.music, '$root/音乐'),
    FilePlace(PlaceKind.pictures, '$root/图片'),
  ];

  @override
  Future<List<FilePlace>> roots() async => [FilePlace(PlaceKind.drive, root)];
}

class _Access implements StorageAccessService {
  @override
  Future<StorageAccess> status() async => StorageAccess.granted;

  @override
  Future<StorageAccess> request() async => StorageAccess.granted;

  @override
  Future<bool> openSettings() async => true;
}

class _Launcher implements FileLauncher {
  @override
  bool get supported => true;

  @override
  Future<bool> openDefault(String path) async => true;

  @override
  Future<bool> reveal(String path) async => true;
}

VaultEntry _entry(
  String id,
  String title, {
  String username = '',
  String password = '',
  String? secret,
  String group = '',
  bool favorite = false,
  String notes = '',
  List<String> urls = const [],
  List<VaultField> fields = const [],
}) => VaultEntry(
  id: id,
  title: title,
  username: username,
  password: password,
  otp: secret == null ? null : OtpParams(secret: secret),
  group: group,
  favorite: favorite,
  notes: notes,
  urls: urls,
  fields: fields,
  createdAt: _now.subtract(const Duration(days: 30)),
  updatedAt: _now.subtract(const Duration(days: 2)),
);

final _vault = VaultData(
  entries: [
    _entry(
      'gh',
      'GitHub',
      username: 'charlie@example.com',
      password: 'k8#Vq2!mLp9@xZ',
      secret: 'JBSWY3DPEHPK3PXP',
      group: '工作',
      favorite: true,
      urls: ['https://github.com'],
      notes: '恢复码放在保险箱里',
    ),
    _entry(
      'gm',
      'Gmail',
      username: 'charlie@gmail.com',
      password: 'correct-horse-battery',
      secret: 'GEZDGNBVGY3TQOJQ',
      favorite: true,
    ),
    _entry(
      'wx',
      '微信',
      username: '138 0000 0000',
      password: 'wx-2026-pass',
      group: '社交',
    ),
    _entry(
      'zfb',
      '支付宝',
      username: 'charlie',
      password: 'alipay!234',
      fields: [
        const VaultField(id: 'p', label: '支付密码', value: '135790', hidden: true),
      ],
    ),
    _entry(
      'aws',
      'AWS',
      username: 'admin',
      password: 'Aws#Root#2026',
      secret: 'MFRGGZDFMZTWQ2LK',
      group: '工作',
    ),
    _entry(
      'steam',
      'Steam',
      username: 'charlie_gamer',
      secret: 'NBSWY3DPEB3W64TMMQQQ',
    ),
    _entry(
      'nas',
      '家里的 NAS',
      username: 'admin',
      password: 'synology-nas',
      urls: ['http://192.168.1.10:5000'],
    ),
    _entry('bili', '哔哩哔哩', username: 'charlie', password: 'bili-bili-22'),
    // 「最近删除」里的两条（UI-7）
    _entry(
      'old-mail',
      '旧邮箱',
      username: 'charlie@163.com',
      password: 'old-163',
    ).copyWith(deletedAt: _now.subtract(const Duration(days: 3))),
    _entry(
      'old-forum',
      'V2EX',
      username: 'charlie',
      password: 'v2ex-pass',
    ).copyWith(deletedAt: _now.subtract(const Duration(days: 20))),
  ],
);

class _Screens {
  _Screens(this.tester, this.prefix);

  final WidgetTester tester;
  final String prefix;
  final _boundary = GlobalKey();
  late ProviderContainer container;
  late Directory tmp;

  Future<void> settle({int rounds = 6}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> shot(String name) async {
    final full = '$prefix-$name';
    if (_only.isNotEmpty && !full.contains(_only)) return;
    await settle();
    final boundary =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('${_out.path}/$full.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  Future<void> go(String location) async {
    container.read(routerProvider).go(location);
    await settle();
  }

  Future<void> start(Size size) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    tmp = Directory.systemTemp.createTempSync('mosaic_screens_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    // 示例文件
    final docs = Directory('${tmp.path}/文档')..createSync(recursive: true);
    Directory('${docs.path}/项目资料').createSync();
    Directory('${docs.path}/照片备份').createSync();
    File('${docs.path}/周报.md').writeAsStringSync(
      '# 周报\n\n## 本周完成\n\n- 密码模块的安全自查\n- 发布 0.3.0\n\n## 下周计划\n\n1. 界面打磨\n2. 视频播放器\n',
    );
    File('${docs.path}/notes.txt').writeAsStringSync('随手记\n' * 20);
    File('${docs.path}/main.dart').writeAsStringSync(_sampleDart);
    File('${docs.path}/预算.csv').writeAsStringSync('a,b\n1,2\n');
    Directory('${tmp.path}/下载').createSync();
    File('${tmp.path}/下载/安装包.zip').writeAsBytesSync(List.filled(2048, 7));
    File('${tmp.path}/下载/发票-2026-11.pdf').writeAsStringSync('%PDF-1.4');
    // 示例图片（和封面一样的渐变图），图片文件夹里网格能看到缩略图
    final pictures = Directory('${tmp.path}/图片')..createSync();
    await tester.runAsync(() async {
      for (final (i, name) in [
        '海边.png',
        '夕阳.png',
        '山路.png',
        '街角.png',
      ].indexed) {
        File('${pictures.path}/$name').writeAsBytesSync(await _cover(i + 1));
      }
    });
    // 示例歌曲（封面是真的 PNG）
    final music = Directory('${tmp.path}/音乐')..createSync();
    final albums = _tracks.map((t) => t.$3).toSet().toList();
    final covers = <String, Uint8List>{};
    await tester.runAsync(() async {
      for (final (i, a) in albums.indexed) {
        covers[a] = await _cover(i);
      }
    });
    for (final (i, t) in _tracks.indexed) {
      writeTrack(
        music,
        '${t.$3}/${i + 1}.mp3',
        '${t.$1}|${t.$2}|${t.$3}|${t.$4}',
      );
    }
    // 一开始在放的那首（曲库里的第一首：Afterglow/5.mp3「Midnight Drive」）有歌词
    File('${music.path}/Afterglow/5.lrc').writeAsStringSync(
      [
        for (final (i, line) in const [
          '晚风停靠在旧站台',
          '路灯一盏一盏亮起来',
          '你说海岸线很长',
          '长到走不完一个夏天',
          '',
          '潮水退去的时候',
          '我们把名字写在沙滩',
          'Midnight comes, the city hums',
          '晚风停靠 不说再见',
        ].indexed)
          '[00:${(i * 4).toString().padLeft(2, '0')}.00]$line',
      ].join('\n'),
    );
    TrackTags tags(String path) {
      final p = File(path).readAsStringSync().split('|');
      return TrackTags(
        title: p[0],
        artist: p[1],
        album: p[2],
        durationMs: int.parse(p[3]),
        cover: covers[p[2]],
        coverMime: 'image/png',
      );
    }

    Stream<ScanEvent> scan(ScanRequest request) async* {
      final events = <ScanEvent>[];
      runScan(request, tags, events.add, batchSize: 4);
      yield* Stream.fromIterable(events);
    }

    // 装好一个脚本插件（例子「字数统计」：没有首页小组件），插件管理页、详情页看得到
    var plugins = const PluginLoad();
    await tester.runAsync(() async {
      final store = PluginStore(Directory('${tmp.path}/_plugins'));
      await store.install(
        await PluginPackage.fromDirectory(
          Directory('docs/plugins/examples/$_scriptPlugin'),
          pluginL10n,
        ),
      );
      plugins = await store.loadAll(pluginL10n);
    });
    final keys = MemoryKeyStore();
    final engine = FakeMediaPlayer();
    container = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [
            const HomeModule(),
            MusicModule(openDatabase: (_) => memoryDb(), scanRunner: scan),
            const FilesModule(),
            AuthenticatorModule(keyStore: keys),
            const SettingsModule(),
          ],
          plugins: plugins,
        ),
        // 真机上只有电脑能从文件夹导入、新建插件（测试环境里看的是 Linux，总是电脑）
        canImportFolderProvider.overrideWithValue(
          defaultTargetPlatform == TargetPlatform.windows,
        ),
        audioAccessProvider.overrideWithValue(_Granted()),
        pickMusicFolderProvider.overrideWithValue(
          (_) async => Uri.directory(music.path),
        ),
        mediaPlayerFactoryProvider.overrideWithValue(() => engine),
        mediaSessionProvider.overrideWithValue(FakeMediaSession()),
        filePlacesProvider.overrideWithValue(_Places(tmp.path)),
        storageAccessProvider.overrideWithValue(_Access()),
        fileLauncherProvider.overrideWithValue(_Launcher()),
        directoryListerProvider.overrideWithValue(
          (p) async => listDirectorySync(p),
        ),
        filesNowProvider.overrideWithValue(() => _now.millisecondsSinceEpoch),
        authenticatorClockProvider.overrideWithValue(() => _now),
        secureClipboardProvider.overrideWithValue(FakeSecureClipboard()),
        backupFilesProvider.overrideWithValue(FakeBackupFiles()),
        clipboardImageProvider.overrideWithValue(FakeClipboardImage()),
        qrCameraProvider.overrideWithValue(FakeQrCamera()),
        // 访问密码直接算、次数少（截图里要设一次）
        ...accessPasswordTestOverrides,
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      final store = VaultStore(
        dir: container.read(appPathsProvider).moduleDir('authenticator'),
        keys: keys,
        log: Logger('screens.seed'),
      );
      await store.load();
      await store.save(_vault);
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: UncontrolledProviderScope(
          container: container,
          child: const MosaicApp(),
        ),
      ),
    );
    await settle();
  }

  /// 记几笔「最近看过的文件」（首页「最近文件」有内容）
  Future<void> openSomeFiles() async {
    final prefs = container.read(filesPrefsProvider.notifier);
    await tester.runAsync(() async {
      for (final name in ['main.dart', '预算.csv', 'notes.txt', '周报.md']) {
        await prefs.recordOpened('${tmp.path}/文档/$name');
      }
    });
    await settle();
  }

  /// 加好曲库、放一首歌（迷你播放条）
  Future<void> addMusic() async {
    await go('/music');
    await tester.tap(find.text('添加音乐文件夹').first);
    await settle(rounds: 20);
    await tester.pump(const Duration(seconds: 3));
    final tracks = (await tester.runAsync(
      () => container.read(musicLibraryProvider).db.allTracks(),
    ))!;
    // 不在 runAsync 里等：假播放器的有些步骤靠假时钟走
    unawaited(container.read(musicPlayerProvider).playList(tracks, start: 0));
    await settle();
    // 收藏几首、建两个歌单
    final store = container.read(playlistStoreProvider);
    final byTitle = {for (final t in tracks) t.title: t.trackKey};
    // 和上面一样不在 runAsync 里等（数据库的写入要靠假时钟走），写完多等几轮
    Future<void> seed() async {
      for (final t in ['灯塔', 'City Lights', '纸短情长']) {
        await store.setFavorite(byTitle[t]!, favorite: true);
      }
      await store.createPlaylist(
        '通勤路上',
        trackKeys: [
          for (final t in ['Midnight Drive', '退潮以后', 'Morning Tea', '北方的雪'])
            byTitle[t]!,
        ],
      );
      await store.createPlaylist(
        '睡前',
        trackKeys: [byTitle['Window Seat']!, byTitle['雨落青石']!],
      );
    }

    unawaited(seed());
    await settle(rounds: 10);
  }

  /// 密码的其他几页（UI-7）：最近删除、有字段的条目、编辑、新建加上验证码和字段、生成器、
  /// 设了访问密码的列表、锁屏。最后把访问密码关掉，后面的设置页照旧
  Future<void> vaultPages() async {
    await go('/authenticator/trash');
    await shot('35-vault-trash');
    await go('/authenticator/entry?id=zfb');
    await shot('36-vault-entry-fields');
    // 点了以后自己等：用关键词只截别的页面时，shot 不等
    await go('/authenticator/entry?id=gh');
    await tester.tap(find.text('编辑').last);
    await settle();
    await shot('37-vault-edit');
    await go('/authenticator/new');
    await tester.tap(find.byIcon(AppIcons.magicWand));
    await settle();
    await shot('39-vault-generator');
    await tester.tap(find.text('取消').last);
    await settle();
    // 手机上这两个按钮在屏幕下面（Dock 后面）：先滚到屏幕中间再点，不然点到的是 Dock
    for (final label in ['添加验证码', '添加字段']) {
      await Scrollable.ensureVisible(
        tester.element(find.text(label)),
        alignment: 0.4,
      );
      await settle(rounds: 2);
      await tester.tap(find.text(label));
      await settle(rounds: 2);
    }
    await shot('38-vault-new-sections');
    final lock = container.read(vaultLockProvider.notifier);
    await tester.runAsync(() => lock.setPassword('1234'));
    await go('/authenticator');
    await shot('40-vault-list-lock');
    lock.lock();
    await settle();
    await shot('41-vault-locked');
    await tester.runAsync(lock.turnOff);
    await settle();
  }

  /// 文件的其他几页（UI-6）：代码、图片、其他类型的预览，最近，网格视图，收藏的文件夹
  Future<void> filesPages() async {
    String view(String p) =>
        '/files/places/view?path=${Uri.encodeQueryComponent('${tmp.path}/$p')}';
    String open(String p) =>
        '/files/places/open?path=${Uri.encodeQueryComponent('${tmp.path}/$p')}';
    await go(view('文档/main.dart'));
    await shot('28-files-preview-code');
    await go(view('图片/海边.png'));
    await settle(rounds: 12); // 图片要真的读文件、解码
    await shot('29-files-preview-image');
    await go(view('下载/安装包.zip'));
    await shot('30-files-preview-info');
    final prefs = container.read(filesPrefsProvider.notifier);
    unawaited(prefs.addFavorite('${tmp.path}/文档/项目资料'));
    await go(open('下载'));
    await shot('31-files-folder-other');
    unawaited(prefs.setViewMode(FileViewMode.grid));
    await go(open('图片'));
    await settle(rounds: 12); // 缩略图
    await shot('32-files-folder-grid');
    unawaited(prefs.setViewMode(FileViewMode.list));
    await go('/files/places');
    await shot('33-files-places-favorite');
    await openSomeFiles();
    await go('/files/recent');
    await shot('34-files-recent');
  }

  /// 设置的其他几页（UI-8）：拉到底、自定义强调色、插件详情（原生、脚本）、调试日志。
  /// 开源许可不截：测试环境里没有登记许可，是空的
  Future<void> settingsPages() async {
    await go('/settings');
    final list = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(list.first).position;
    position.jumpTo(position.maxScrollExtent);
    await settle(rounds: 2);
    await shot('42-settings-bottom');
    position.jumpTo(0);
    await settle(rounds: 2);
    await tester.tap(find.byIcon(AppIcons.plus).first);
    await settle();
    await shot('43-settings-accent');
    await tester.tapAt(const Offset(4, 4)); // 点外面关掉
    await settle();
    await go('/settings/plugins/music');
    await shot('44-plugin-native');
    await go('/settings/plugins/$_scriptPlugin');
    await shot('45-plugin-script');
    await go('/settings/plugins/$_scriptPlugin/logs');
    await shot('46-plugin-logs');
  }

  /// 命令面板里搜东西：命令和歌曲（灰字是艺人）；密码（灰字是用户名，带复制按钮）
  Future<void> paletteSearch() async {
    for (final (query, name) in [
      ('g', '48-palette-search'),
      ('git', '47-palette-vault'),
    ]) {
      await tester.enterText(
        find.descendant(
          of: find.byType(CommandPalette),
          matching: find.byType(EditableText),
        ),
        query,
      );
      await settle(rounds: 10);
      await shot(name);
    }
  }

  /// 音乐的详情页、歌单、正在播放、播放队列（UI-5）
  Future<void> musicPages() async {
    final index = container.read(libraryIndexProvider).requireValue;
    await go(albumLocation(index.albums.first.id));
    await shot('19-music-album');
    await go(artistLocation(index.artists.first.id));
    await shot('20-music-artist');
    await go('/music/folders');
    await shot('21-music-folders');
    await go(folderLocation('${tmp.path}/音乐/${_tracks.first.$3}'));
    await shot('22-music-folder');
    await go('/music/playlists');
    await shot('23-music-playlists');
    await go(playlistLocation('favorites'));
    await shot('24-music-favorites');
    await go('/music/songs');
    // 从播放条打开（和点按钮一样），截完从它所在的导航栈关掉
    BuildContext bar() => tester.element(find.byType(MusicPlayerBar).first);
    Future<void> close(Type page) async {
      tester
          .state<NavigatorState>(
            find
                .ancestor(
                  of: find.byType(page),
                  matching: find.byType(Navigator),
                )
                .first,
          )
          .pop();
      await settle();
    }

    unawaited(showQueue(bar()));
    await settle(); // 只截一部分时 shot 不等，这里自己等面板出来
    await shot('25-music-queue');
    await close(QueueView);
    unawaited(openNowPlaying(bar()));
    await settle(rounds: 20); // 封面、歌词都要真的读文件
    await shot('26-music-nowplaying');
    // 下一首没有歌词
    unawaited(container.read(musicPlayerProvider).next());
    await settle(rounds: 20);
    await shot('27-music-nowplaying-nolyrics');
    await close(NowPlayingPage);
  }
}

void main() {
  setUpAll(() async {
    _out.createSync(recursive: true);
    await _loadFonts();
  });

  for (final (platform, size, tag, darkToo) in const [
    (TargetPlatform.windows, Size(1280, 800), 'pc', true),
    (TargetPlatform.android, Size(390, 844), 'phone', true),
    // 窄一点的电脑窗口：图标侧栏（600–1000）、密码只有列表不分栏。只截浅色，省时间
    (TargetPlatform.windows, Size(820, 720), 'pcnarrow', false),
    // 电脑窗口能拖到的最窄（360）：Dock、表格少几列、设置行叠起来
    (TargetPlatform.windows, Size(360, 720), 'pcmin', false),
  ]) {
    for (final dark in [false, if (darkToo) true]) {
      final prefix = '$tag-${dark ? 'dark' : 'light'}';
      testWidgets(prefix, (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        // 测试环境默认把阴影画成没有模糊的硬边（为了截图比对稳定），截图要看真实效果
        debugDisableShadows = false;
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        try {
          final s = _Screens(tester, prefix);
          await s.start(size);
          await s.shot('01-home-empty');
          await s.go('/music');
          await s.shot('03-music-empty');
          await s.addMusic();
          await s.go('/home');
          await s.shot('04-home');
          await s.go('/music/songs');
          await s.shot('05-music-songs');
          await s.go('/music/albums');
          await s.shot('06-music-albums');
          await s.go('/music/artists');
          await s.shot('07-music-artists');
          await s.musicPages();
          await s.go('/files');
          await s.shot('08-files');
          await s.go(
            '/files/places/open?path=${Uri.encodeQueryComponent('${s.tmp.path}/文档')}',
          );
          await s.shot('09-files-folder');
          await s.go(
            '/files/places/view?path=${Uri.encodeQueryComponent('${s.tmp.path}/文档/周报.md')}',
          );
          await s.shot('10-files-preview-md');
          await s.filesPages();
          await s.go('/authenticator');
          await s.shot('11-vault-list');
          await s.go('/authenticator/entry?id=gh');
          await s.shot('12-vault-entry');
          await s.go('/authenticator/new');
          await s.shot('13-vault-new');
          await s.go('/authenticator/backup');
          await s.shot('14-vault-backup');
          await s.vaultPages();
          await s.go('/settings');
          await s.shot('15-settings');
          await s.go('/settings/plugins');
          await s.shot('16-settings-plugins');
          // 首页有内容时：在放歌、看过几个文件
          await s.openSomeFiles();
          await s.go('/home');
          await s.shot('18-home-full');
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await s.shot('17-palette');
          await s.paletteSearch();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await s.settle();
          await s.settingsPages();
          await tester.pumpWidget(const SizedBox());
          await s.settle();
        } finally {
          debugDefaultTargetPlatformOverride = null;
          debugDisableShadows = true;
        }
      });
    }
  }
}

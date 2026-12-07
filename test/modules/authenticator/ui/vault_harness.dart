import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/app/app.dart';
import 'package:mosaic/app/router.dart';
import 'package:mosaic/core/platform/clipboard_image.dart';
import 'package:mosaic/core/platform/qr_camera.dart';
import 'package:mosaic/core/platform/secure_clipboard.dart';
import 'package:mosaic/core/services/app_paths.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/modules/authenticator/authenticator_module.dart';
import 'package:mosaic/modules/authenticator/data/backup_files.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/domain/access_password.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/backup_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';
import 'package:mosaic/modules/home/home_module.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/fake_secure_clipboard.dart';
import '../../../helpers/io_harness.dart';
import '../../../helpers/memory_key_store.dart';

/// 密码模块界面测试里「现在」的时间
final vaultTestNow = DateTime.utc(2026, 12, 4, 8, 0, 10);

/// 密码模块界面测试的公共部分：内存里的系统安全存储、假的安全剪贴板、启动 App 进「密码」。
/// 每个测试新建一个（`setUp`）。
class VaultHarness {
  final MemoryKeyStore keys = MemoryKeyStore();

  /// 模块里的「现在」（[authenticatorClockProvider]）。改它就是时间过去了（不会让计时器走）
  DateTime now = vaultTestNow;

  /// 启动前先设好访问密码（P6-9），启动后是锁着的
  Future<void> presetAccessPassword(String password) async {
    final hash = await AccessPasswordHash.create(
      password,
      iterations: vaultTestIterations,
      hasher: testAccessPasswordHasher,
    );
    keys.values[VaultStore.accessPasswordKeyName] = hash.toBytes();
  }

  /// 假的安全剪贴板（不碰系统剪贴板）
  final FakeSecureClipboard clipboard = FakeSecureClipboard();

  /// 复制过的内容
  List<String> get copied => clipboard.copied;

  /// 假的「选文件」「选图片」「另存为」
  final FakeBackupFiles files = FakeBackupFiles();

  /// 假的剪贴板图片（默认像 Windows 一样能读；`supported = false` 像安卓）
  final FakeClipboardImage clipboardImage = FakeClipboardImage();
  final FakeQrCamera camera = FakeQrCamera();

  /// 启动 App，打开 `/authenticator`。[seed] 先写进保险库；[beforeStart] 在启动前调用（比如删掉钥匙）
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    VaultData? seed,
    void Function()? beforeStart,
    Size size = const Size(1280, 900),
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final container = ProviderContainer(
      overrides: [
        ...testAppOverrides(
          modules: [
            const HomeModule(),
            AuthenticatorModule(keyStore: keys),
          ],
        ),
        authenticatorClockProvider.overrideWithValue(() => now),
        secureClipboardProvider.overrideWithValue(clipboard),
        backupFilesProvider.overrideWithValue(files),
        clipboardImageProvider.overrideWithValue(clipboardImage),
        qrCameraProvider.overrideWithValue(camera),
        // 60 万次 PBKDF2 在测试里要算好几秒
        backupIterationsProvider.overrideWithValue(vaultTestIterations),
        quietKeyIterationsProvider.overrideWithValue(vaultTestIterations),
        ...accessPasswordTestOverrides,
        ...overrides,
      ],
    );
    addTearDown(container.dispose);
    if (seed != null) {
      await tester.runAsync(() async {
        final store = VaultStore(
          dir: container.read(appPathsProvider).moduleDir('authenticator'),
          keys: keys,
          log: Logger('test.seed'),
        );
        await store.load();
        await store.save(seed);
      });
    }
    beforeStart?.call();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MosaicApp()),
    );
    await settleIo(tester);
    container.read(routerProvider).go('/authenticator');
    await settleIo(tester);
    return container;
  }
}

/// 测试里加密备份、访问密码的 PBKDF2 次数（平时 60 万次、10 万次）
const vaultTestIterations = 1000;

/// 测试里直接算访问密码的校验值（不开 isolate：假时钟里等不到）
Future<Uint8List> testAccessPasswordHasher(
  String password,
  Uint8List salt,
  int iterations,
) async => deriveAccessPasswordHash(password, salt, iterations);

/// 访问密码（P6-9）在测试里：直接算、次数少
final List<Override> accessPasswordTestOverrides = [
  accessPasswordHasherProvider.overrideWithValue(testAccessPasswordHasher),
  accessPasswordIterationsProvider.overrideWithValue(vaultTestIterations),
];

/// 测试用的「选文件」「另存为」：选文件返回 [next]，另存为记在 [saved] 里
class FakeBackupFiles implements BackupFiles {
  /// 下一次「选文件」选到的（null = 用户取消）
  PickedImportFile? next;

  /// 存过的：（文件名，内容）
  final List<(String, Uint8List)> saved = [];

  /// 存过的文件类型（和 [saved] 一一对应）
  final List<String> savedTypes = [];

  /// 设成 true 时假装用户在另存为里点了取消
  bool cancelSave = false;

  /// 让下一次「选文件」选到 [bytes]
  void pickNext(String name, List<int> bytes) => next = PickedImportFile(
    name: name,
    length: bytes.length,
    read: () async => Uint8List.fromList(bytes),
  );

  @override
  Future<PickedImportFile?> pick({required String title}) async => next;

  /// 下一次「选图片」选到的（null = 用户取消）
  PickedImportFile? nextImage;

  /// 让下一次「选图片」选到 [bytes]
  void pickImageNext(String name, List<int> bytes) =>
      nextImage = PickedImportFile(
        name: name,
        length: bytes.length,
        read: () async => Uint8List.fromList(bytes),
      );

  @override
  Future<PickedImportFile?> pickImage({required String title}) async =>
      nextImage;

  @override
  Future<bool> save({
    required String title,
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/json',
  }) async {
    if (cancelSave) return false;
    saved.add((fileName, bytes));
    savedTypes.add(mimeType);
    return true;
  }
}

/// 占位文字是 [placeholder] 的输入框
Finder vaultField(String placeholder) => find.descendant(
  of: find.widgetWithText(AppTextField, placeholder),
  matching: find.byType(EditableText),
);

/// 往输入框里打字：先滚到看得见的地方（在窗口外面时，测试工具打的字会丢）
Future<void> typeInto(WidgetTester tester, Finder f, String text) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.enterText(f, text);
  await tester.pumpAndSettle();
}

/// 表单比窗口长：先滚到看得见的地方再点
Future<void> tapFinder(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settleIo(tester);
}

Future<void> tapText(WidgetTester tester, String text) =>
    tapFinder(tester, find.text(text).last);

/// 图标按钮按读屏文字找（我们的 Tooltip 来自 material_ui，find.byTooltip 认不出）
Future<void> tapTooltip(WidgetTester tester, String tooltip) =>
    tapFinder(tester, find.bySemanticsLabel(tooltip).last);

/// 轻提示 2 秒后才消失，等它走完（不然测试结束时还有定时器没走完）
Future<void> letToastsGo(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

/// 保险库现在的内容
VaultData vaultData(ProviderContainer c) =>
    c.read(vaultControllerProvider).value!.data!;

/// 一条测试用的条目
VaultEntry testEntry(
  String id, {
  String title = '',
  bool favorite = false,
  String group = '',
}) => VaultEntry(
  id: id,
  createdAt: vaultTestNow,
  updatedAt: vaultTestNow,
  title: title,
  favorite: favorite,
  group: group,
);

/// 测试用的剪贴板图片：[dib] 是剪贴板里的位图（null = 没有图片），[busy] 时打不开剪贴板
class FakeClipboardImage implements ClipboardImage {
  @override
  bool supported = true;

  Uint8List? dib;
  bool busy = false;

  @override
  Future<Uint8List?> readDib() async {
    if (busy) throw const ClipboardImageException();
    return dib;
  }
}

/// 假的相机（P6-7b）：默认没有相机（[supported] 是 false），测扫码时打开。
/// [failures] 里排着下几次打开的结果（null 是打开成功）；[see] 让相机「看到」一个二维码
class FakeQrCamera implements QrCamera {
  @override
  bool supported = false;

  final List<QrCameraError?> failures = [];
  int opens = 0;
  int settingsOpened = 0;

  /// 最近一次打开的
  FakeQrSession? session;

  @override
  Future<QrCameraSession> open() async {
    opens++;
    if (failures.isNotEmpty) {
      final error = failures.removeAt(0);
      if (error != null) throw QrCameraException(error);
    }
    return session = FakeQrSession();
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }

  void see(String text) => session!._codes.add(text);
}

class FakeQrSession implements QrCameraSession {
  final _codes = StreamController<String>.broadcast();
  bool closed = false;
  bool torch = false;

  /// 设成 false：这台设备没有闪光灯
  bool torchWorks = true;

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Widget buildPreview() => const SizedBox.expand(key: ValueKey('camera'));

  @override
  Future<bool> setTorch(bool on) async {
    if (!torchWorks) return false;
    torch = on;
    return true;
  }

  @override
  Future<void> close() async {
    closed = true;
    torch = false;
    await _codes.close();
  }
}

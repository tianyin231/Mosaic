import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/access_password.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';

/// 离开 Mosaic 多久重新上锁（设置里选，P6-9）。默认 5 分钟（用户 2026-12-07 定的）
enum RelockAfter {
  minute1(1),
  minutes5(5),
  minutes15(15);

  const RelockAfter(this.minutes);

  /// 存进设置的值
  final int minutes;

  Duration get duration => Duration(minutes: minutes);

  static const defaultValue = RelockAfter.minutes5;

  /// 读设置：没存过、存的值不认识时用默认的 5 分钟
  static RelockAfter fromMinutes(int? minutes) => values.firstWhere(
    (v) => v.minutes == minutes,
    orElse: () => defaultValue,
  );
}

/// 离开多久重新上锁。只是偏好，放普通设置（`authenticator.relockMinutes`）
final relockAfterProvider =
    NotifierProvider<RelockAfterController, RelockAfter>(
      RelockAfterController.new,
    );

class RelockAfterController extends Notifier<RelockAfter> {
  @override
  RelockAfter build() => RelockAfter.fromMinutes(
    ref
        .watch(moduleContextProvider(authenticatorModuleId))
        .settings
        .getInt(AuthenticatorSettingKeys.relockMinutes),
  );

  Future<void> set(RelockAfter value) async {
    if (value == state) return;
    state = value;
    await ref
        .read(moduleContextProvider(authenticatorModuleId))
        .settings
        .setInt(AuthenticatorSettingKeys.relockMinutes, value.minutes);
  }
}

/// 算访问密码的校验值。平时放进后台 isolate；测试里换成直接算的
final accessPasswordHasherProvider = Provider<AccessPasswordHasher>(
  (ref) => isolateAccessPasswordHasher,
);

/// 新设访问密码时的 PBKDF2 次数（已经存着的按它自己记的次数算）。测试里换成很少的
final accessPasswordIterationsProvider = Provider<int>(
  (ref) => defaultAccessPasswordIterations,
);

/// 访问密码（P6-9）现在的样子：没设（[enabled] 为 false），或者设了、锁着 / 开着。
@immutable
class VaultLockState {
  const VaultLockState.off() : _hash = null, locked = false;

  const VaultLockState._(AccessPasswordHash this._hash, {required this.locked});

  final AccessPasswordHash? _hash;

  /// 锁着：「密码」的页面只显示锁屏，命令面板搜不到条目、复制不了
  final bool locked;

  /// 设了访问密码
  bool get enabled => _hash != null;
}

/// 访问密码：锁上、解锁，设置、修改、关闭，忘了时清空重来（模块说明第 2、10 节）。
///
/// 什么时候锁：打开 App（模块初始化）时；离开 Mosaic（不是 [AppLifecycleState.resumed]：
/// 手机切到后台、电脑上窗口没在用、锁屏）超过 [relockAfterProvider] 的时间。在 Mosaic 里一直用着不锁。
/// 离开时开一个计时器（电脑上窗口还看得见，到时间就锁上）；回来时再按时钟对一次
/// （手机在后台时计时器可能不走）。
final vaultLockProvider = AsyncNotifierProvider<VaultLock, VaultLockState>(
  VaultLock.new,
  retry: (_, _) => null,
);

class VaultLock extends AsyncNotifier<VaultLockState> {
  late VaultStore _store;
  DateTime? _awaySince;
  Timer? _relockTimer;

  DateTime _now() => ref.read(authenticatorClockProvider)();

  AccessPasswordHasher get _hasher => ref.read(accessPasswordHasherProvider);

  @override
  Future<VaultLockState> build() async {
    await ref.watch(moduleReadyProvider(authenticatorModuleId).future);
    final owner = ref.read(moduleRegistryProvider).byId(authenticatorModuleId);
    final store = owner is VaultStoreOwner
        ? (owner as VaultStoreOwner).vaultStore
        : null;
    if (store == null) throw StateError('密码模块还没有初始化');
    _store = store;

    final listener = AppLifecycleListener(onStateChange: _onLifecycle);
    ref.onDispose(() {
      listener.dispose();
      _relockTimer?.cancel();
    });

    // 读不出（系统存储出错）、内容不对：抛出去，锁屏换成「读不出访问密码」
    final bytes = await store.readAccessPassword();
    if (bytes == null) return const VaultLockState.off();
    return VaultLockState._(AccessPasswordHash.fromBytes(bytes), locked: true);
  }

  void _onLifecycle(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _relockTimer?.cancel();
      _relockTimer = null;
      final since = _awaySince;
      _awaySince = null;
      if (since != null &&
          !_now().isBefore(since.add(ref.read(relockAfterProvider).duration))) {
        lock();
      }
    } else if (_awaySince == null) {
      _awaySince = _now();
      _relockTimer = Timer(ref.read(relockAfterProvider).duration, lock);
    }
  }

  /// 锁上（离开太久、点了「上锁」）。没设访问密码时什么都不做
  void lock() {
    final s = state.value;
    if (s == null || !s.enabled || s.locked) return;
    state = AsyncData(VaultLockState._(s._hash!, locked: true));
  }

  /// 输对了就解锁。返回对不对
  Future<bool> unlock(String password) async {
    final s = state.value;
    if (s == null) return false;
    final hash = s._hash;
    if (hash == null) return true;
    final ok = await hash.verify(password, _hasher);
    // 验证的时候可能又被锁了一次、换了密码：按现在的状态解锁
    final now = state.value;
    if (ok && ref.mounted && now != null && identical(now._hash, hash)) {
      state = AsyncData(VaultLockState._(hash, locked: false));
    }
    return ok;
  }

  /// [password] 是不是现在的访问密码（修改、关闭前问一下）。没设时总是 false
  Future<bool> check(String password) async {
    final hash = state.value?._hash;
    return hash != null && await hash.verify(password, _hasher);
  }

  /// 设置（或换成）新的访问密码，之后是开着的（刚输过）。存不进去时抛 KeyStoreException，什么都不变
  Future<void> setPassword(String password) async {
    final hash = await AccessPasswordHash.create(
      password,
      iterations: ref.read(accessPasswordIterationsProvider),
      hasher: _hasher,
    );
    await _store.writeAccessPassword(hash.toBytes());
    if (ref.mounted) {
      state = AsyncData(VaultLockState._(hash, locked: false));
    }
  }

  /// 关掉访问密码（调用前先 [check]）。删不掉时抛 KeyStoreException，还是开着
  Future<void> turnOff() async {
    await _store.deleteAccessPassword();
    if (ref.mounted) state = const AsyncData(VaultLockState.off());
  }

  /// 忘了访问密码：清空保险库和访问密码，从头开始（`VaultStore.wipe`）
  Future<void> forget() async {
    await _store.wipe();
    ref.invalidate(vaultControllerProvider);
    if (ref.mounted) state = const AsyncData(VaultLockState.off());
  }

  /// 读不出访问密码时重试
  void retry() => ref.invalidateSelf();
}

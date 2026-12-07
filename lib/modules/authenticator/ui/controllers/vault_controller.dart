import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/modules/authenticator/data/vault_store.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

/// 现在的时间。测试里换成固定的（验证码、删除时间要能算准）
final authenticatorClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// 新条目、新字段的 id（UUID v7，ADR-0003）。测试里可以换成固定的
final authenticatorIdProvider = Provider<String Function()>(
  (ref) => const Uuid().v7,
);

/// 「最近删除」里放多久（模块说明第 2 节）
const trashKeepDays = 30;

/// 保险库现在的样子：读好了（[data]），或者打不开（[problem]）。
@immutable
class VaultState {
  const VaultState.ready(
    VaultData this.data, {
    this.recovered = false,
    this.saveFailed = false,
  }) : problem = null;

  const VaultState.failed(VaultProblem this.problem)
    : data = null,
      recovered = false,
      saveFailed = false;

  final VaultData? data;
  final VaultProblem? problem;

  /// 正本坏了、打开的是上一版：列表顶上提醒一次
  final bool recovered;

  /// 最近一次改动没存上（磁盘满了、系统安全存储出错）：列表顶上提醒，可以重试
  final bool saveFailed;

  VaultState _with({VaultData? data, bool? recovered, bool? saveFailed}) =>
      VaultState.ready(
        data ?? this.data!,
        recovered: recovered ?? this.recovered,
        saveFailed: saveFailed ?? this.saveFailed,
      );
}

/// 读写保险库。在模块页面里（页面在 ModuleGate 后面）、命令面板的搜索里（外壳先初始化好模块，P6-8）用。
///
/// 改动先改界面、再排队写盘（[VaultStore.save]）；写不进去时 [VaultState.saveFailed] 为 true，
/// 界面上能重试。模块关掉再打开时跟着 moduleReadyProvider 重新读。
final vaultControllerProvider =
    AsyncNotifierProvider<VaultController, VaultState>(
      VaultController.new,
      retry: (_, _) => null,
    );

class VaultController extends AsyncNotifier<VaultState> {
  late VaultStore _store;

  DateTime _now() => ref.read(authenticatorClockProvider)().toUtc();

  @override
  Future<VaultState> build() async {
    await ref.watch(moduleReadyProvider(authenticatorModuleId).future);
    final owner = ref.read(moduleRegistryProvider).byId(authenticatorModuleId);
    final store = owner is VaultStoreOwner
        ? (owner as VaultStoreOwner).vaultStore
        : null;
    if (store == null) throw StateError('密码模块还没有初始化');
    _store = store;

    final load = await store.load();
    final data = load.data;
    if (data == null) return VaultState.failed(load.problem!);

    // 「最近删除」里放了超过 30 天的，彻底删掉
    final cutoff = _now().subtract(const Duration(days: trashKeepDays));
    final cleaned = data.purgeDeletedBefore(cutoff);
    var saveFailed = false;
    if (cleaned.entries.length != data.entries.length) {
      try {
        await store.save(cleaned);
      } on Exception {
        saveFailed = true; // VaultStore 记了日志
      }
    }
    return VaultState.ready(
      cleaned,
      recovered: load.recovered,
      saveFailed: saveFailed,
    );
  }

  /// 新条目、新字段的 id
  String newId() => ref.read(authenticatorIdProvider)();

  /// 一条空的新条目（还没存）
  VaultEntry newEntry() {
    final now = _now();
    return VaultEntry(id: newId(), createdAt: now, updatedAt: now);
  }

  /// 新建或修改一条（[VaultEntry.updatedAt] 改成现在）。返回存没存上
  Future<bool> saveEntry(VaultEntry entry) =>
      _commit((d) => d.upsert(entry, _now()));

  /// 移到「最近删除」
  Future<bool> delete(String id) => _commit((d) => d.delete(id, _now()));

  Future<bool> restore(String id) => _commit((d) => d.restore(id, _now()));

  /// 彻底删除（只用在「最近删除」里）
  Future<bool> purge(String id) => _commit((d) => d.purge(id));

  /// 清空「最近删除」
  Future<bool> emptyTrash() =>
      _commit((d) => VaultData(entries: [...d.active], extra: d.extra));

  Future<bool> toggleFavorite(String id) => _commit((d) {
    final e = d.byId(id);
    return e == null ? d : d.upsert(e.copyWith(favorite: !e.favorite), _now());
  });

  /// 照导入前算好的 [plan] 加条目、补验证码（`domain/vault_import.dart`）。返回存没存上
  Future<bool> importPlan(ImportPlan plan) =>
      _commit((d) => applyImport(d, plan, _now()));

  /// 上次没存上：把现在的内容再存一次
  Future<bool> retrySave() => _commit((d) => d);

  /// 不再提醒「打开的是上一版」
  void dismissRecovered() {
    final s = state.value;
    if (s?.data != null) state = AsyncData(s!._with(recovered: false));
  }

  /// 打不开时重新读一次
  void retryLoad() => ref.invalidateSelf();

  /// 打不开时「重新开始」：旧文件改名留着，钥匙删掉，之后是空的
  Future<void> startOver() async {
    await _store.setAsideUnreadable(_now());
    ref.invalidateSelf();
  }

  Future<bool> _commit(VaultData Function(VaultData) change) async {
    final current = state.value;
    final data = current?.data;
    if (current == null || data == null) return false;
    final next = change(data);
    state = AsyncData(current._with(data: next));
    try {
      await _store.save(next);
    } on Exception {
      // VaultStore 已经记了日志（只有出错的种类，没有内容）
      _setSaveFailed(true);
      return false;
    }
    _setSaveFailed(false);
    return true;
  }

  void _setSaveFailed(bool failed) {
    if (!ref.mounted) return;
    final s = state.value;
    if (s?.data == null || s!.saveFailed == failed) return;
    state = AsyncData(s._with(saveFailed: failed));
  }
}

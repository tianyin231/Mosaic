import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

/// 现在的保险库格式版本（`vault.bin` 解开后的 `schema`）。**改了格式就加 1，并在 [vaultMigrations] 里写迁移**（铁律 6）。
const int currentVaultSchema = 1;

/// 一步迁移：把 schema N 的内容改成 N + 1 的。
typedef VaultMigration = Map<String, Object?> Function(
  Map<String, Object?> json,
);

/// 从 schema N 升到 N + 1 的迁移，键是 N。现在还没有（schema 1 是第一版）。
const Map<int, VaultMigration> vaultMigrations = {};

/// 保险库是更新的 App 存的（schema 比 [currentVaultSchema] 大）：这个版本读不懂，也**不能写**
/// （写了会把新版本的东西弄丢）。界面提示用户更新 App。
class VaultTooNewException implements Exception {
  const VaultTooNewException(this.schema);

  final int schema;

  @override
  String toString() => 'VaultTooNewException(schema $schema)';
}

/// 把读到的内容一步步迁移到 [current]。返回迁移后的内容和原来的 schema（相等 = 没迁移）。
///
/// 没有 `schema`、不是整数：[VaultFormatException]；比 [current] 大：[VaultTooNewException]；
/// 中间缺了哪一步的迁移：[StateError]（是代码写漏了）。
({Map<String, Object?> json, int fromSchema}) migrateVaultJson(
  Object? json, {
  Map<int, VaultMigration> migrations = vaultMigrations,
  int current = currentVaultSchema,
}) {
  if (json is! Map<String, Object?>) {
    throw const VaultFormatException('vault');
  }
  final from = json['schema'];
  if (from is! int || from < 1) throw const VaultFormatException('schema');
  if (from > current) throw VaultTooNewException(from);
  var data = json;
  for (var schema = from; schema < current; schema++) {
    final step = migrations[schema];
    if (step == null) throw StateError('缺少 schema $schema → ${schema + 1} 的迁移');
    data = {...step(data), 'schema': schema + 1};
  }
  return (json: data, fromSchema: from);
}

/// 整个保险库（`{"schema":1,"entries":[…]}`）。不可变：每个修改方法返回新的。
class VaultData {
  const VaultData({this.entries = const [], this.extra = const {}});

  /// 读**已经迁移到 [currentVaultSchema]** 的内容（先用 [migrateVaultJson]）。
  /// 类型不对、id 重复抛 [VaultFormatException]。
  factory VaultData.fromJson(Map<String, Object?> json) {
    if (json['schema'] != currentVaultSchema) {
      throw const VaultFormatException('schema');
    }
    final list = json['entries'];
    if (list is! List) throw const VaultFormatException('entries');
    final entries = [for (final e in list) VaultEntry.fromJson(e)];
    final ids = <String>{};
    for (final e in entries) {
      if (!ids.add(e.id)) throw const VaultFormatException('entries.id');
    }
    return VaultData(
      entries: List.unmodifiable(entries),
      extra: Map.unmodifiable({
        for (final e in json.entries)
          if (e.key != 'schema' && e.key != 'entries') e.key: e.value,
      }),
    );
  }

  /// 所有条目，包括「最近删除」里的。顺序就是添加的顺序（列表怎么排由界面决定）
  final List<VaultEntry> entries;

  /// 不认识的顶层字段，原样留着
  final Map<String, Object?> extra;

  /// 没删的
  Iterable<VaultEntry> get active => entries.where((e) => !e.isDeleted);

  /// 「最近删除」里的
  Iterable<VaultEntry> get trash => entries.where((e) => e.isDeleted);

  VaultEntry? byId(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// 新加或者换掉同一个 id 的条目，[updatedAt] 改成 [now]。
  VaultData upsert(VaultEntry entry, DateTime now) {
    final saved = entry.copyWith(updatedAt: now.toUtc());
    final index = entries.indexWhere((e) => e.id == entry.id);
    final next = [...entries];
    if (index < 0) {
      next.add(saved);
    } else {
      next[index] = saved;
    }
    return _with(next);
  }

  /// 原样加进 [more]（导入用，时间不改）。id 已经有了的不加
  VaultData appendAll(Iterable<VaultEntry> more) {
    final ids = {for (final e in entries) e.id};
    return _with([
      ...entries,
      for (final e in more)
        if (ids.add(e.id)) e,
    ]);
  }

  /// 放进「最近删除」。没有这个 id 时不变
  VaultData delete(String id, DateTime now) => _update(
    id,
    (e) => e.copyWith(deletedAt: now.toUtc(), updatedAt: now.toUtc()),
  );

  /// 从「最近删除」拿回来
  VaultData restore(String id, DateTime now) =>
      _update(id, (e) => e.copyWith(restore: true, updatedAt: now.toUtc()));

  /// 彻底删掉（不进「最近删除」）
  VaultData purge(String id) => _with([
    for (final e in entries)
      if (e.id != id) e,
  ]);

  /// 彻底删掉 [cutoff] 之前放进「最近删除」的（30 天自动清理用）
  VaultData purgeDeletedBefore(DateTime cutoff) => _with([
    for (final e in entries)
      if (!(e.deletedAt?.isBefore(cutoff) ?? false)) e,
  ]);

  Map<String, Object?> toJson() => {
    ...extra,
    'schema': currentVaultSchema,
    'entries': [for (final e in entries) e.toJson()],
  };

  VaultData _update(String id, VaultEntry Function(VaultEntry) change) =>
      _with([for (final e in entries) e.id == id ? change(e) : e]);

  VaultData _with(List<VaultEntry> next) =>
      VaultData(entries: List.unmodifiable(next), extra: extra);
}

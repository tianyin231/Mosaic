import 'package:mosaic/modules/authenticator/domain/otp_problem.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';

/// 保险库的文件内容不对（类型错了、缺了必须有的字段）。
///
/// **消息里不带任何内容**：可能进日志，内容里可能有密码。
class VaultFormatException implements Exception {
  const VaultFormatException(this.where);

  /// 哪里不对（字段名，不带值）
  final String where;

  @override
  String toString() => 'VaultFormatException($where)';
}

/// 自定义字段（「随意补全」：安全问题、PIN、恢复码……，`docs/modules/authenticator.md` 5.1 节）。
class VaultField {
  const VaultField({
    required this.id,
    this.label = '',
    this.value = '',
    this.hidden = false,
    this.extra = const {},
  });

  factory VaultField.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const VaultFormatException('fields[]');
    }
    return VaultField(
      id: _string(json, 'id', required: true),
      label: _string(json, 'label'),
      value: _string(json, 'value'),
      hidden: _bool(json, 'hidden'),
      extra: _extra(json, const {'id', 'label', 'value', 'hidden'}),
    );
  }

  final String id;
  final String label;
  final String value;

  /// 显示成圆点（恢复码、PIN 这类）
  final bool hidden;

  /// 不认识的字段（以后的版本加的），原样留着
  final Map<String, Object?> extra;

  VaultField copyWith({String? label, String? value, bool? hidden}) =>
      VaultField(
        id: id,
        label: label ?? this.label,
        value: value ?? this.value,
        hidden: hidden ?? this.hidden,
        extra: extra,
      );

  Map<String, Object?> toJson() => {
    ...extra,
    'id': id,
    'label': label,
    'value': value,
    'hidden': hidden,
  };

  // 不带内容：可能进日志
  @override
  String toString() => 'VaultField($id)';
}

/// 一个条目：一个网站或服务（`docs/modules/authenticator.md` 5.1 节）。
///
/// 除了 [id] 和时间，**每一项都可以空着**，以后再补。不可变：改的时候用 [copyWith] 得到新的。
class VaultEntry {
  const VaultEntry({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.title = '',
    this.username = '',
    this.password = '',
    this.urls = const [],
    this.otp,
    this.notes = '',
    this.fields = const [],
    this.group = '',
    this.favorite = false,
    this.deletedAt,
    this.extra = const {},
  });

  /// 读文件里的一条。类型不对抛 [VaultFormatException]。
  ///
  /// `otp` 解不出来（密钥不对、参数不支持）时**不报错**：原样留在 [extra] 里（保存时照样写回去，不会丢），
  /// [otp] 是 null。
  factory VaultEntry.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const VaultFormatException('entries[]');
    }
    final extra = _extra(json, _known);
    final otp = _otp(json['otp']);
    if (otp == null && json['otp'] != null) extra['otp'] = json['otp'];

    final urls = json['urls'];
    if (urls != null && (urls is! List || urls.any((u) => u is! String))) {
      throw const VaultFormatException('urls');
    }
    final fields = json['fields'];
    if (fields != null && fields is! List) {
      throw const VaultFormatException('fields');
    }
    return VaultEntry(
      id: _string(json, 'id', required: true),
      title: _string(json, 'title'),
      username: _string(json, 'username'),
      password: _string(json, 'password'),
      urls: urls == null
          ? const []
          : List.unmodifiable((urls as List).cast<String>()),
      otp: otp,
      notes: _string(json, 'notes'),
      fields: fields == null
          ? const []
          : List.unmodifiable((fields as List).map(VaultField.fromJson)),
      group: _string(json, 'group'),
      favorite: _bool(json, 'favorite'),
      createdAt: _time(json, 'createdAt')!,
      updatedAt: _time(json, 'updatedAt')!,
      deletedAt: _time(json, 'deletedAt', required: false),
      extra: Map.unmodifiable(extra),
    );
  }

  static const Set<String> _known = {
    'id',
    'title',
    'username',
    'password',
    'urls',
    'otp',
    'notes',
    'fields',
    'group',
    'favorite',
    'createdAt',
    'updatedAt',
    'deletedAt',
  };

  final String id;
  final String title;
  final String username;
  final String password;
  final List<String> urls;

  /// 验证码设置；没有验证码是 null
  final OtpParams? otp;
  final String notes;
  final List<VaultField> fields;

  /// 分组，空的 = 未分组
  final String group;

  /// 常用：排在最上面
  final bool favorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// 不是 null = 在「最近删除」里
  final DateTime? deletedAt;

  /// 不认识的字段（以后的版本加的）原样留着；解不出来的 `otp` 也在这里
  final Map<String, Object?> extra;

  bool get isDeleted => deletedAt != null;

  /// 改出一个新的条目。要清掉验证码用 `clearOtp: true`，从「最近删除」拿回来用 `restore: true`。
  /// **不会自动改 [updatedAt]**：用 `VaultData` 的方法改条目，它们会改
  VaultEntry copyWith({
    String? title,
    String? username,
    String? password,
    List<String>? urls,
    OtpParams? otp,
    bool clearOtp = false,
    String? notes,
    List<VaultField>? fields,
    String? group,
    bool? favorite,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool restore = false,
  }) {
    // 换了或清掉验证码时，留在 extra 里的旧的（解不出来的）也不要了
    final dropRawOtp = (otp != null || clearOtp) && extra.containsKey('otp');
    return VaultEntry(
      id: id,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      title: title ?? this.title,
      username: username ?? this.username,
      password: password ?? this.password,
      urls: urls == null ? this.urls : List.unmodifiable(urls),
      otp: clearOtp ? null : (otp ?? this.otp),
      notes: notes ?? this.notes,
      fields: fields == null ? this.fields : List.unmodifiable(fields),
      group: group ?? this.group,
      favorite: favorite ?? this.favorite,
      deletedAt: restore ? null : (deletedAt ?? this.deletedAt),
      extra: dropRawOtp ? Map.unmodifiable({...extra}..remove('otp')) : extra,
    );
  }

  Map<String, Object?> toJson() {
    final otp = this.otp;
    return {
      ...extra,
      'id': id,
      'title': title,
      'username': username,
      'password': password,
      'urls': urls,
      if (otp != null)
        'otp': {
          'secret': otp.secret,
          'algorithm': otp.algorithm.label,
          'digits': otp.digits,
          'period': otp.period,
        },
      'notes': notes,
      'fields': [for (final f in fields) f.toJson()],
      'group': group,
      'favorite': favorite,
      'createdAt': _timeText(createdAt),
      'updatedAt': _timeText(updatedAt),
      'deletedAt': deletedAt == null ? null : _timeText(deletedAt!),
    };
  }

  // 不带内容：可能进日志
  @override
  String toString() => 'VaultEntry($id)';
}

String _timeText(DateTime t) => t.toUtc().toIso8601String();

String _string(Map<String, Object?> json, String key, {bool required = false}) {
  final value = json[key];
  if (value == null && !required) return '';
  if (value is! String || (required && value.isEmpty)) {
    throw VaultFormatException(key);
  }
  return value;
}

bool _bool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return false;
  if (value is! bool) throw VaultFormatException(key);
  return value;
}

DateTime? _time(Map<String, Object?> json, String key, {bool required = true}) {
  final value = json[key];
  if (value == null && !required) return null;
  if (value is! String) throw VaultFormatException(key);
  final time = DateTime.tryParse(value);
  if (time == null) throw VaultFormatException(key);
  return time.toUtc();
}

Map<String, Object?> _extra(Map<String, Object?> json, Set<String> known) => {
  for (final e in json.entries)
    if (!known.contains(e.key)) e.key: e.value,
};

OtpParams? _otp(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final secret = json['secret'];
  final algorithm = OtpAlgorithm.parse('${json['algorithm'] ?? 'SHA1'}');
  final digits = json['digits'] ?? 6;
  final period = json['period'] ?? 30;
  if (secret is! String ||
      algorithm == null ||
      digits is! int ||
      period is! int) {
    return null;
  }
  try {
    return OtpParams(
      secret: secret,
      algorithm: algorithm,
      digits: digits,
      period: period,
    );
  } on OtpFormatException {
    return null;
  }
}

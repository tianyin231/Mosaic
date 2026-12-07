import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/command.dart';
import 'package:mosaic/core/platform/shortcuts.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/password_generator.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/entry_clipboard.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_lock.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_selection.dart';
import 'package:mosaic/modules/authenticator/ui/vault_actions.dart';
import 'package:mosaic/modules/authenticator/ui/vault_routes.dart';

/// 命令面板里的「密码」（P6-8，模块说明第 4 节）。
///
/// - 命令：「新建密码」；「生成一个密码」（照生成器上次的选项，直接复制）
/// - 搜索：和列表的搜索一样（带拼音），名字对上的在前。回车 / 点一下打开条目；
///   「复制密码」（Ctrl+C）、「复制验证码」（Ctrl+Shift+C）。**结果里不出现密码和验证码本身**，
///   复制时才从保险库里取（拿的是那一刻的）
///
/// 命令的 `run(context)` 没有 WidgetRef：从 `ProviderScope.containerOf` 取。
List<AppCommand> vaultCommands(BuildContext context) {
  final l10n = context.l10n;
  List<String> words(String s) => s.split(' ');
  return [
    AppCommand(
      id: 'new',
      title: l10n.authenticator_cmdNew,
      icon: AppIcons.plus,
      keywords: words(l10n.authenticator_cmdNewKeywords),
      run: (c) => c.go(VaultRoutes.create),
    ),
    AppCommand(
      id: 'generate',
      title: l10n.authenticator_cmdGenerate,
      icon: AppIcons.magicWand,
      keywords: words(l10n.authenticator_cmdGenerateKeywords),
      run: (c) => unawaited(_generateAndCopy(c)),
    ),
  ];
}

Future<void> _generateAndCopy(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  final password = generatePassword(
    container.read(generatorOptionsProvider),
    container.read(passwordRandomProvider),
  );
  return copyEntryTextWith(
    context,
    clearAfter: container.read(copyClearAfterProvider),
    copy: container.read(entryClipboardProvider),
    text: password,
    what: context.l10n.authenticator_newPassword,
  );
}

/// 搜还在用的条目（不含最近删除）。保险库打不开、访问密码锁着（P6-9）时什么都不给。
/// 外壳先初始化好模块才调用
Future<List<SearchResult>> searchVault(
  BuildContext context,
  String query,
) async {
  // context 只在第一个 await 之前用
  final l10n = context.l10n;
  final container = ProviderScope.containerOf(context, listen: false);
  if (!await _unlocked(container)) return const [];
  final data = (await container.read(vaultControllerProvider.future)).data;
  if (data == null) return const [];
  final copyPassword = l10n.authenticator_copyWhat(
    l10n.authenticator_fieldPassword,
  );
  final copyCode = l10n.authenticator_copyWhat(l10n.authenticator_fieldOtp);
  return [
    for (final e in searchEntriesRanked(data.active, query))
      SearchResult(
        title: entryDisplayTitle(e) ?? l10n.authenticator_untitled,
        subtitle: _subtitle(e),
        icon: AppIcons.key,
        open: (c) => _open(c, e.id),
        actions: [
          if (e.password.isNotEmpty)
            SearchAction(
              title: copyPassword,
              icon: AppIcons.password,
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyC),
              run: (c) => unawaited(_copy(c, e.id, _Field.password)),
            ),
          if (e.otp != null)
            SearchAction(
              title: copyCode,
              icon: AppIcons.lockKey,
              shortcut: AppShortcuts.primary(
                LogicalKeyboardKey.keyC,
                shift: true,
              ),
              run: (c) => unawaited(_copy(c, e.id, _Field.code)),
            ),
        ],
      ),
  ];
}

/// 右边的小字：用户名（和名字一样时不重复），没有就是第一个网址的域名
String? _subtitle(VaultEntry e) {
  final user = e.username.trim();
  if (user.isNotEmpty && user != entryDisplayTitle(e)) return user;
  final host = e.urls.isEmpty ? null : urlHost(e.urls.first);
  return host == entryDisplayTitle(e) ? null : host;
}

/// 打开：交给列表页（它知道自己多宽：两栏时在右边显示，窄的时候推入条目页）
void _open(BuildContext context, String id) {
  ProviderScope.containerOf(
    context,
    listen: false,
  ).read(vaultOpenRequestProvider.notifier).request(id);
  context.go(VaultRoutes.home);
}

/// 访问密码没设，或者已经解锁。读不出访问密码时当成锁着
Future<bool> _unlocked(ProviderContainer container) async {
  try {
    return !(await container.read(vaultLockProvider.future)).locked;
  } on Exception {
    return false;
  }
}

enum _Field { password, code }

/// 复制时才去保险库里取（搜到以后在别处改了、删了、锁上了也不会复制旧的）
Future<void> _copy(BuildContext context, String id, _Field field) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = context.l10n;
  if (container.read(vaultLockProvider).value?.locked != false) return;
  final e = container.read(vaultControllerProvider).value?.data?.byId(id);
  if (e == null || e.isDeleted) return;
  final otp = e.otp;
  final (text, what) = switch (field) {
    _Field.password => (e.password, l10n.authenticator_fieldPassword),
    _Field.code when otp != null => (
      totpCode(otp, container.read(authenticatorClockProvider)()),
      l10n.authenticator_fieldOtp,
    ),
    _Field.code => (null, null),
  };
  if (text == null || what == null || text.isEmpty) return;
  await copyEntryTextWith(
    context,
    clearAfter: container.read(copyClearAfterProvider),
    copy: container.read(entryClipboardProvider),
    text: text,
    what: what,
  );
}

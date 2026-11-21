import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// 开源许可：按名字列出（字体、图标、Dart 包），点一行展开许可原文。
///
/// 内容来自 Flutter 的 [LicenseRegistry]：Dart 包的许可由构建工具自动收集，
/// 字体和图标的许可在 `design/theme/font_licenses.dart` 里登记。
class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key});

  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
  late final Future<Map<String, List<String>>> _licenses = _collect();
  final Set<String> _expanded = {};

  static Future<Map<String, List<String>>> _collect() async {
    final byPackage = <String, List<String>>{};
    await for (final entry in LicenseRegistry.licenses) {
      final text = entry.paragraphs.map((p) => p.text).join('\n\n');
      for (final package in entry.packages) {
        byPackage.putIfAbsent(package, () => []).add(text);
      }
    }
    final names = byPackage.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return {for (final n in names) n: byPackage[n]!};
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final inset = AppLayout.pageInset(t.formFactor);
    return SafeArea(
      child: FutureBuilder<Map<String, List<String>>>(
        future: _licenses,
        builder: (context, snapshot) {
          final licenses = snapshot.data;
          return ListView(
            padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.xxl),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppLayout.readableMaxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          AppIconButton(
                            icon: AppIcons.caretLeft,
                            tooltip: '返回',
                            onPressed: () => context.pop(),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text('开源许可', style: t.text.title),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (licenses == null)
                        Text(
                          '正在读取…',
                          style: t.text.callout.copyWith(
                            color: t.colors.textSecondary,
                          ),
                        )
                      else
                        SettingsGroup(
                          children: [
                            for (final MapEntry(key: name, value: texts)
                                in licenses.entries)
                              _LicenseRow(
                                name: name,
                                texts: texts,
                                expanded: _expanded.contains(name),
                                onTap: () => setState(() {
                                  if (!_expanded.remove(name)) {
                                    _expanded.add(name);
                                  }
                                }),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LicenseRow extends StatelessWidget {
  const _LicenseRow({
    required this.name,
    required this.texts,
    required this.expanded,
    required this.onTap,
  });

  final String name;
  final List<String> texts;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsRow(
          label: name,
          description: texts.length > 1 ? '${texts.length} 份许可' : null,
          onTap: onTap,
          trailing: Icon(
            expanded ? AppIcons.caretUp : AppIcons.caretDown,
            size: AppIconSizes.list,
            color: t.colors.textTertiary,
          ),
        ),
        if (expanded)
          Padding(
            padding: EdgeInsets.fromLTRB(
              SettingsRow.paddingOf(context),
              0,
              SettingsRow.paddingOf(context),
              AppSpacing.lg,
            ),
            child: Text(
              texts.join('\n\n————\n\n'),
              style: t.text.caption.copyWith(
                fontWeight: FontWeight.w400,
                color: t.colors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

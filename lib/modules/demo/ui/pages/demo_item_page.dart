import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/demo/domain/demo_items.dart';
import 'package:mosaic/modules/demo/ui/widgets/demo_page_frame.dart';

/// 条目详情（子页面）：顶部带返回按钮，检查模块里的二级页面和返回手势。
class DemoItemPage extends StatelessWidget {
  const DemoItemPage({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = demoItemById(itemId);
    if (item == null) {
      return DemoPageFrame(
        children: [
          AppPageHeader(title: l10n.demo_itemTitle),
          EmptyState(
            icon: AppIcons.question,
            title: l10n.demo_itemNotFound,
            message: l10n.demo_itemNotFoundMessage,
          ),
        ],
      );
    }
    return DemoPageFrame(
      children: [
        AppPageHeader(title: item.name, subtitle: item.note),
        SettingsGroup(
          title: l10n.demo_details,
          children: [
            SettingsRow(label: 'id', trailing: Text(item.id)),
            SettingsRow(
              label: l10n.demo_keywords,
              trailing: Text(
                item.keywords.isEmpty
                    ? l10n.demo_none
                    : item.keywords.join(', '),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

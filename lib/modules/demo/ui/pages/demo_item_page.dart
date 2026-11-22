import 'package:flutter/widgets.dart';

import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/modules/demo/domain/demo_items.dart';
import 'package:mosaic/modules/demo/ui/widgets/demo_page_frame.dart';

/// 条目详情（子页面）：顶部带返回按钮，检查模块里的二级页面和返回手势。
class DemoItemPage extends StatelessWidget {
  const DemoItemPage({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    final item = demoItemById(itemId);
    if (item == null) {
      return const DemoPageFrame(
        children: [
          AppPageHeader(title: '示例条目'),
          EmptyState(
            icon: AppIcons.question,
            title: '找不到这个条目',
            message: '它可能已经被删掉了，返回上一页看看',
          ),
        ],
      );
    }
    return DemoPageFrame(
      children: [
        AppPageHeader(title: item.name, subtitle: item.note),
        SettingsGroup(
          title: '详情',
          children: [
            SettingsRow(label: 'id', trailing: Text(item.id)),
            SettingsRow(
              label: '搜索关键词',
              trailing: Text(
                item.keywords.isEmpty ? '无' : item.keywords.join('、'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

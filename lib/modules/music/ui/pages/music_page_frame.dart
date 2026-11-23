import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/modules/music/ui/widgets/player_bar.dart';

/// 音乐模块页面的外框：能滚动、左右留页面边距、底部避开 Dock；最下面是播放条（P2-9 挪进外壳）。
///
/// [header] 是顶部不滚出去的部分之前的内容（标题等），[slivers] 是列表和网格。
class MusicPageFrame extends StatelessWidget {
  const MusicPageFrame({
    super.key,
    required this.header,
    required this.slivers,
  });

  final Widget header;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final inset = AppLayout.pageInset(t.formFactor);
    // SafeArea：手机布局下避开底部的 Dock（外壳把 Dock 的高度加进了 padding）
    return SafeArea(
      child: Column(
        children: [
          Expanded(child: _scroll(inset)),
          const MusicPlayerBar(),
        ],
      ),
    );
  }

  Widget _scroll(double inset) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.lg),
          sliver: SliverToBoxAdapter(child: header),
        ),
        for (final s in slivers)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            sliver: s,
          ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
      ],
    );
  }
}

/// 列表下面「没有结果」之类的说明
class MusicNotice extends StatelessWidget {
  const MusicNotice(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: t.text.body.copyWith(color: t.colors.textSecondary),
        ),
      ),
    );
  }
}

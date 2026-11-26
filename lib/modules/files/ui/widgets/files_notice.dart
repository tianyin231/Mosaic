import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 列表位置上的一句说明（「这个文件夹是空的」之类）
class FilesNotice extends StatelessWidget {
  const FilesNotice(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xxxl,
        horizontal: AppSpacing.lg,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: t.text.body.copyWith(color: t.colors.textSecondary),
      ),
    );
  }
}

/// 「正在读取…」：读得快时（大多数文件夹）不出现，避免闪一下
class DelayedReading extends StatefulWidget {
  const DelayedReading({super.key});

  @override
  State<DelayedReading> createState() => _DelayedReadingState();
}

class _DelayedReadingState extends State<DelayedReading> {
  Timer? _timer;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(AppMotion.loadingDelay, () {
      if (mounted) setState(() => _show = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _show ? 1 : 0,
    duration: AppMotion.standard,
    child: FilesNotice(context.l10n.common_reading),
  );
}

import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/home/domain/greeting.dart';

/// 问候语：「早上好」「晚上好」……
String greetingText(AppLocalizations l10n, DateTime time) =>
    switch (dayPeriodOf(time)) {
      DayPeriod.lateNight => l10n.home_greetingLateNight,
      DayPeriod.morning => l10n.home_greetingMorning,
      DayPeriod.noon => l10n.home_greetingNoon,
      DayPeriod.afternoon => l10n.home_greetingAfternoon,
      DayPeriod.evening => l10n.home_greetingEvening,
    };

/// 日期：「11 月 20 日 · 星期四」
String dateText(AppLocalizations l10n, DateTime time) =>
    l10n.home_date(time.month, time.day, l10n.home_weekday('${time.weekday}'));

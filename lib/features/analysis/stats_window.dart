import '../../core/utils/dates.dart';

/// 분석 탭 그래프의 기간.
enum StatsPeriod {
  week('1주'),
  month('1달'),
  halfYear('6개월'),
  year('1년');

  const StatsPeriod(this.label);

  final String label;
}

/// 그래프 막대 하나가 묶는 단위.
enum StatsBucketUnit { day, week, month }

/// 분석 기간 창: [period]와 [offset](0 = 지금, 1 = 바로 전 기간 …)으로 정한
/// 시작·끝 날짜(둘 다 포함, 시각 없음). 끝은 오늘을 넘지 않는다.
class StatsWindow {
  const StatsWindow._({
    required this.period,
    required this.offset,
    required this.start,
    required this.end,
    required DateTime today,
  }) : _today = today; // ignore: prefer_initializing_formals

  /// 지금 시각 [now] 기준 [period] 창. [offset]은 0 이상.
  factory StatsWindow.of(StatsPeriod period, DateTime now, {int offset = 0}) {
    final today = dateOnly(now);
    DateTime back(int days) =>
        DateTime(today.year, today.month, today.day - days);
    switch (period) {
      case StatsPeriod.week:
      case StatsPeriod.month:
      case StatsPeriod.halfYear:
        final length = _lengthDays[period]!;
        final end = back(length * offset);
        return StatsWindow._(
          period: period,
          offset: offset,
          start: DateTime(end.year, end.month, end.day - (length - 1)),
          end: end,
          today: today,
        );
      case StatsPeriod.year:
        final lastMonth = DateTime(today.year, today.month - 12 * offset);
        final monthEnd = DateTime(lastMonth.year, lastMonth.month + 1, 0);
        return StatsWindow._(
          period: period,
          offset: offset,
          start: DateTime(lastMonth.year, lastMonth.month - 11),
          end: monthEnd.isAfter(today) ? today : monthEnd,
          today: today,
        );
    }
  }

  /// [date]가 들어 있는 [period] 창(분석 탭 달력에서 날짜를 고를 때). 오늘 이후면 지금 창.
  factory StatsWindow.containing(
    StatsPeriod period,
    DateTime now,
    DateTime date,
  ) {
    final today = dateOnly(now);
    final day = dateOnly(date);
    if (!day.isBefore(today)) return StatsWindow.of(period, now);
    final offset = switch (period) {
      StatsPeriod.year =>
        ((today.year * 12 + today.month) - (day.year * 12 + day.month)) ~/ 12,
      _ => daysBetween(day, today) ~/ _lengthDays[period]!,
    };
    return StatsWindow.of(period, now, offset: offset);
  }

  static const _lengthDays = {
    StatsPeriod.week: 7,
    StatsPeriod.month: 30,
    StatsPeriod.halfYear: 182,
  };

  final StatsPeriod period;
  final int offset;
  final DateTime start;
  final DateTime end;
  final DateTime _today;

  StatsBucketUnit get unit => switch (period) {
    StatsPeriod.week || StatsPeriod.month => StatsBucketUnit.day,
    StatsPeriod.halfYear => StatsBucketUnit.week,
    StatsPeriod.year => StatsBucketUnit.month,
  };

  /// [time]의 날짜가 창 안인지.
  bool contains(DateTime time) {
    final d = dateOnly(time);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  /// 막대마다 시작 날짜, 오름차순.
  List<DateTime> bucketStarts() => switch (unit) {
    StatsBucketUnit.day => [
      for (var i = 0; i <= daysBetween(start, end); i++)
        DateTime(start.year, start.month, start.day + i),
    ],
    StatsBucketUnit.week => [
      for (var i = 0; i * 7 <= daysBetween(start, end); i++)
        DateTime(start.year, start.month, start.day + 7 * i),
    ],
    StatsBucketUnit.month => [
      for (var i = 0; i < 12; i++) DateTime(start.year, start.month + i),
    ],
  };

  /// 창 날짜 수(양끝 포함).
  int get dayCount => daysBetween(start, end) + 1;

  /// "2026년 11월 28일~12월 4일", 1년은 "2025년 12월~2026년 11월".
  String get rangeLabel {
    final sameYear = start.year == end.year;
    if (period == StatsPeriod.year) {
      return '${start.year}년 ${start.month}월~'
          '${sameYear ? '' : '${end.year}년 '}${end.month}월';
    }
    return '${start.year}년 ${start.month}월 ${start.day}일~'
        '${sameYear ? '' : '${end.year}년 '}${end.month}월 ${end.day}일';
  }

  StatsWindow previous() => StatsWindow.of(period, _today, offset: offset + 1);

  /// 지금 기간이면 null.
  StatsWindow? next() =>
      offset == 0 ? null : StatsWindow.of(period, _today, offset: offset - 1);
}

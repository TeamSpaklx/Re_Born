import '../../core/utils/dates.dart';
import '../entries/models/entry.dart';
import 'emotion_stats_builder.dart';

/// 영향 요인 하나의 기간 통계: 고른 일기 수와 그 일기들의 평균 점수(−5~+5).
class FactorStat {
  const FactorStat(this.label, this.count, this.average);

  final String label;
  final int count;
  final double average;
}

/// 분석 탭 "무엇이 마음을 움직였나요" 카드의 데이터.
class FactorStats {
  const FactorStats({required this.best, required this.hard});

  /// 평균이 0보다 큰 요인, 높은 순 최대 [FactorStats.top]개.
  final List<FactorStat> best;

  /// 평균이 0보다 작은 요인, 낮은 순 최대 [FactorStats.top]개.
  final List<FactorStat> hard;

  bool get isEmpty => best.isEmpty && hard.isEmpty;

  /// 이 횟수 이상 고른 요인만 센다(한 번은 우연일 수 있어서).
  static const minCount = 2;
  static const top = 3;
}

/// [entries]에서 [now]까지 [period] 안의 일기로 요인별 평균 점수를 낸다.
/// 같은 평균이면 많이 고른 요인, 그다음 이름 순.
FactorStats buildFactorStats(
  List<Entry> entries,
  DateTime now,
  StatsPeriod period,
) {
  final scores = <String, List<int>>{};
  for (final e in entries) {
    final diff = daysBetween(e.createdAt, now);
    if (diff < 0 || diff >= period.days) continue;
    for (final f in e.factors.toSet()) {
      scores.putIfAbsent(f, () => []).add(e.score);
    }
  }
  final stats = [
    for (final MapEntry(key: label, value: list) in scores.entries)
      if (list.length >= FactorStats.minCount)
        FactorStat(
          label,
          list.length,
          list.reduce((a, b) => a + b) / list.length,
        ),
  ];
  int byCountThenName(FactorStat a, FactorStat b) {
    final c = b.count.compareTo(a.count);
    return c != 0 ? c : a.label.compareTo(b.label);
  }

  final best = stats.where((s) => s.average > 0).toList()
    ..sort((a, b) {
      final c = b.average.compareTo(a.average);
      return c != 0 ? c : byCountThenName(a, b);
    });
  final hard = stats.where((s) => s.average < 0).toList()
    ..sort((a, b) {
      final c = a.average.compareTo(b.average);
      return c != 0 ? c : byCountThenName(a, b);
    });
  return FactorStats(
    best: best.take(FactorStats.top).toList(),
    hard: hard.take(FactorStats.top).toList(),
  );
}

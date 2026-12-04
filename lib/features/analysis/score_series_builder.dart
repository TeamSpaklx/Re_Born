import '../../core/utils/dates.dart';
import '../entries/models/entry.dart';
import 'stats_window.dart';

/// 그래프 막대 하나: [start]~[end](양끝 포함) 일기의 평균 점수(−5~+5).
class ScoreBucket {
  const ScoreBucket({
    required this.start,
    required this.end,
    required this.count,
    required this.average,
  });

  final DateTime start;
  final DateTime end;
  final int count;

  /// 일기가 없으면 null.
  final double? average;
}

/// 분석 탭 감정 수치 그래프의 데이터.
class ScoreSeries {
  const ScoreSeries({
    required this.window,
    required this.buckets,
    required this.entryCount,
    required this.average,
  });

  final StatsWindow window;

  /// 빈 막대까지 모두, 날짜 오름차순.
  final List<ScoreBucket> buckets;
  final int entryCount;

  /// 창 안 일기 하나하나의 점수 평균. 일기가 없으면 null.
  final double? average;
}

/// [entries] 중 [window] 안의 일기를 막대 단위로 묶어 평균을 낸다.
ScoreSeries buildScoreSeries(List<Entry> entries, StatsWindow window) {
  final starts = window.bucketStarts();
  final scores = [for (final _ in starts) <int>[]];
  for (final e in entries) {
    if (!window.contains(e.createdAt)) continue;
    final day = dateOnly(e.createdAt);
    final i = starts.lastIndexWhere((s) => !s.isAfter(day));
    scores[i].add(e.score);
  }
  double? avg(List<int> list) =>
      list.isEmpty ? null : list.reduce((a, b) => a + b) / list.length;
  final all = scores.expand((s) => s).toList();
  return ScoreSeries(
    window: window,
    buckets: [
      for (var i = 0; i < starts.length; i++)
        ScoreBucket(
          start: starts[i],
          end: i + 1 < starts.length
              ? DateTime(
                  starts[i + 1].year,
                  starts[i + 1].month,
                  starts[i + 1].day - 1,
                )
              : window.end,
          count: scores[i].length,
          average: avg(scores[i]),
        ),
    ],
    entryCount: all.length,
    average: avg(all),
  );
}

/// 지난 기간 대비 평균 차이(current − previous). 한쪽이라도 일기가 없으면 null.
double? scoreTrend(ScoreSeries current, ScoreSeries previous) {
  final c = current.average;
  final p = previous.average;
  return c == null || p == null ? null : c - p;
}

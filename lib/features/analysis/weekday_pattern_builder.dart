import '../entries/models/entry.dart';
import 'stats_window.dart';

/// 요일별 평균 감정 수치. 인덱스 0 = 월요일 … 6 = 일요일.
class WeekdayPattern {
  const WeekdayPattern({required this.averages, required this.counts});

  /// 그 요일 일기가 없으면 null.
  final List<double?> averages;
  final List<int> counts;

  /// 기록 있는 요일이 3개 이상이어야 패턴으로 본다.
  bool get isMeaningful => counts.where((c) => c > 0).length >= 3;

  static const labels = ['월', '화', '수', '목', '금', '토', '일'];
}

/// [entries] 중 [window] 안의 일기로 요일별 평균을 낸다.
WeekdayPattern buildWeekdayPattern(List<Entry> entries, StatsWindow window) {
  final sums = List<int>.filled(7, 0);
  final counts = List<int>.filled(7, 0);
  for (final e in entries) {
    if (!window.contains(e.createdAt)) continue;
    final i = e.createdAt.weekday - 1;
    sums[i] += e.score;
    counts[i]++;
  }
  return WeekdayPattern(
    averages: [
      for (var i = 0; i < 7; i++) counts[i] == 0 ? null : sums[i] / counts[i],
    ],
    counts: counts,
  );
}

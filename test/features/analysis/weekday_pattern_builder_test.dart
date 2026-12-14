import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/analysis/stats_window.dart';
import 'package:reborn_app/features/analysis/weekday_pattern_builder.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';

var _id = 0;
Entry e(DateTime at, int score) => Entry(
  id: 'w${_id++}',
  body: '일기',
  emotion: Emotion.joy,
  intensity: 1,
  score: score,
  createdAt: at,
);

void main() {
  final w = StatsWindow.of(StatsPeriod.month, DateTime(2026, 12, 10, 12));

  test('요일별 평균, 월요일이 0번', () {
    final p = buildWeekdayPattern([
      e(DateTime(2026, 12, 1, 9), 4), // 화
      e(DateTime(2026, 12, 8, 9), 2), // 화
      e(DateTime(2026, 12, 3, 9), -3), // 목
      e(DateTime(2026, 12, 5, 9), 0), // 토
      e(DateTime(2026, 10, 1, 9), 5), // 창 밖
    ], w);
    expect(p.averages, hasLength(7));
    expect(p.averages[1], 3.0);
    expect(p.counts[1], 2);
    expect(p.averages[3], -3.0);
    expect(p.averages[5], 0.0);
    expect(p.averages[0], isNull);
    expect(p.counts[0], 0);
    expect(p.isMeaningful, isTrue);
  });

  test('기록 있는 요일이 3개 미만이면 의미 없음', () {
    final p = buildWeekdayPattern([
      e(DateTime(2026, 12, 1, 9), 4),
      e(DateTime(2026, 12, 3, 9), -3),
    ], w);
    expect(p.isMeaningful, isFalse);
  });
}

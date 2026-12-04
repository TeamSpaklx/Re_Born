import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/analysis/score_series_builder.dart';
import 'package:reborn_app/features/analysis/stats_window.dart';
import 'package:reborn_app/features/analysis_tab/presentation/analysis_header.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';

void main() {
  final now = DateTime(2026, 12, 4, 12);
  final window = StatsWindow.of(StatsPeriod.week, now);
  Entry e(DateTime at) => Entry(
    id: 'x',
    body: '일기',
    emotion: Emotion.joy,
    intensity: 2,
    score: 2,
    createdAt: at,
  );

  test('선택한 막대가 비었거나 범위를 벗어나면 선택 없음으로 본다', () {
    final series = buildScoreSeries([e(DateTime(2026, 12, 3, 9))], window);
    expect(validSelection(series, 5), 5);
    expect(validSelection(series, 4), isNull, reason: '그 칸 일기가 지워짐');
    expect(validSelection(series, 9), isNull);
    expect(validSelection(series, null), isNull);
    final empty = buildScoreSeries(const [], window);
    expect(validSelection(empty, 5), isNull);
  });

  test('추세 글자: 0.05 미만은 0, 그 밖은 부호와 소수 한 자리', () {
    expect(trendText(-0.04), '0');
    expect(trendText(0.049), '0');
    expect(trendText(-0.06), '-0.1');
    expect(trendText(0.8), '+0.8');
    expect(trendText(-3.6), '-3.6');
    expect(trendText(null), '계산할 수 없음');
  });
}

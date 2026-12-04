import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/analysis/score_series_builder.dart';
import 'package:reborn_app/features/analysis/stats_window.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';

final now = DateTime(2026, 12, 4, 12);
var _id = 0;

Entry e(DateTime at, int score) => Entry(
  id: 'e${_id++}',
  body: '일기',
  emotion: score >= 0 ? Emotion.joy : Emotion.sadness,
  intensity: score.abs().clamp(1, 5),
  score: score,
  createdAt: at,
);

void main() {
  test('같은 날 여러 일기는 평균', () {
    final s = buildScoreSeries([
      e(DateTime(2026, 12, 4, 9), 4),
      e(DateTime(2026, 12, 4, 21), -2),
    ], StatsWindow.of(StatsPeriod.week, now));
    expect(s.buckets, hasLength(7));
    expect(s.buckets.last.average, 1.0);
    expect(s.buckets.last.count, 2);
    expect(s.buckets.first.average, isNull);
    expect(s.buckets.first.count, 0);
    expect(s.entryCount, 2);
  });

  test('기간 평균은 막대(일기 있는 칸) 평균의 평균 — 점선이 막대와 같은 기준', () {
    final s = buildScoreSeries([
      e(DateTime(2026, 12, 1, 9), 4),
      e(DateTime(2026, 12, 4, 9), -2),
      e(DateTime(2026, 12, 4, 20), -2),
    ], StatsWindow.of(StatsPeriod.week, now));
    // 일기 단위면 0.0이지만, 막대는 +4와 −2라 평균 +1.0이어야 한다.
    expect(s.average, closeTo(1.0, 1e-9));
  });

  test('창 밖 일기는 세지 않고, 일기가 없으면 평균 null', () {
    final s = buildScoreSeries([
      e(DateTime(2026, 11, 27, 9), 4),
    ], StatsWindow.of(StatsPeriod.week, now));
    expect(s.entryCount, 0);
    expect(s.average, isNull);
  });

  test('6개월은 7일 묶음, 묶음 끝은 다음 묶음 전날', () {
    final w = StatsWindow.of(StatsPeriod.halfYear, now);
    final s = buildScoreSeries([
      e(w.start.add(const Duration(days: 6, hours: 9)), 3),
      e(w.start.add(const Duration(days: 7, hours: 9)), -3),
    ], w);
    expect(s.buckets, hasLength(26));
    expect(s.buckets[0].average, 3);
    expect(s.buckets[1].average, -3);
    expect(
      s.buckets[0].end,
      DateTime(w.start.year, w.start.month, w.start.day + 6),
    );
    expect(s.buckets.last.end, w.end);
  });

  test('1년은 달별 묶음', () {
    final s = buildScoreSeries([
      e(DateTime(2026, 3, 15, 9), 2),
      e(DateTime(2026, 3, 31, 23), 4),
    ], StatsWindow.of(StatsPeriod.year, now));
    final march = s.buckets.firstWhere((b) => b.start.month == 3);
    expect(march.average, 3);
    expect(march.end, DateTime(2026, 3, 31));
  });

  test('추세: 지난 기간 대비 차이, 한쪽이 비면 null', () {
    final w = StatsWindow.of(StatsPeriod.week, now);
    final cur = buildScoreSeries([e(DateTime(2026, 12, 3, 9), -1)], w);
    final prev = buildScoreSeries([
      e(DateTime(2026, 11, 25, 9), -2),
    ], w.previous());
    final empty = buildScoreSeries(const [], w.previous());
    expect(scoreTrend(cur, prev), closeTo(1.0, 1e-9));
    expect(scoreTrend(cur, empty), isNull);
    expect(scoreTrend(empty, cur), isNull);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/analysis/emotion_stats_builder.dart';
import 'package:reborn_app/features/analysis/highlights_builder.dart';
import 'package:reborn_app/features/analysis/score_series_builder.dart';
import 'package:reborn_app/features/analysis/weekday_pattern_builder.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';

var _id = 0;
Entry e(DateTime at, Emotion emotion, int score) => Entry(
  id: 'h${_id++}',
  body: '일기',
  emotion: emotion,
  intensity: score.abs().clamp(1, 5),
  score: score,
  createdAt: at,
);

List<String> highlightsFor(List<Entry> entries, StatsWindow window) =>
    buildHighlights(
      current: buildScoreSeries(entries, window),
      previous: buildScoreSeries(entries, window.previous()),
      stats: buildEmotionStats(entries, window),
      weekdays: buildWeekdayPattern(entries, window),
    );

void main() {
  final now = DateTime(2026, 12, 4, 12);
  final week = StatsWindow.of(StatsPeriod.week, now);

  test('추세가 오르면 올랐어요, 비슷하면 비슷해요', () {
    final up = highlightsFor([
      e(DateTime(2026, 11, 25, 9), Emotion.sadness, -2),
      e(DateTime(2026, 12, 3, 9), Emotion.sadness, -1),
      e(DateTime(2026, 12, 3, 9), Emotion.joy, 1),
    ], week);
    expect(up.first, '지난 기간보다 평균 감정 수치가 2.0점 올랐어요.');

    final down = highlightsFor([
      e(DateTime(2026, 11, 25, 9), Emotion.joy, 2),
      e(DateTime(2026, 12, 3, 9), Emotion.joy, 1),
    ], week);
    expect(down.first, '지난 기간보다 평균 감정 수치가 1.0점 내려갔어요.');

    final same = highlightsFor([
      e(DateTime(2026, 11, 25, 9), Emotion.joy, 2),
      e(DateTime(2026, 12, 3, 9), Emotion.joy, 2),
    ], week);
    expect(same.first, '지난 기간과 평균 감정 수치가 비슷해요.');
  });

  test('가장 자주 느낀 감정과 비율', () {
    final h = highlightsFor([
      e(DateTime(2026, 12, 1, 9), Emotion.sadness, -3),
      e(DateTime(2026, 12, 2, 9), Emotion.sadness, -2),
      e(DateTime(2026, 12, 3, 9), Emotion.joy, 2),
      e(DateTime(2026, 12, 4, 9), Emotion.anxiety, -1),
      e(DateTime(2026, 12, 4, 10), Emotion.neutral, 0),
    ], week);
    expect(h, contains('가장 자주 느낀 감정은 슬픔이에요(40%).'));
  });

  test('받침 없는 말은 예요', () {
    expect(koreanCopula('슬픔'), '이에요');
    expect(koreanCopula('보라'), '예요');
  });

  test('1주에는 요일 문장이 없고 기록한 날 문장으로 채운다, 최대 3개', () {
    final h = highlightsFor([
      e(DateTime(2026, 12, 1, 9), Emotion.joy, 3),
      e(DateTime(2026, 12, 2, 9), Emotion.joy, 1),
      e(DateTime(2026, 12, 3, 9), Emotion.joy, 2),
    ], week);
    expect(h.any((s) => s.contains('요일에')), isFalse);
    expect(h, contains('7일 중 3일 기록했어요.'));
    expect(h.length, lessThanOrEqualTo(3));
  });

  test('1달에는 기분이 가장 좋았던 요일', () {
    final month = StatsWindow.of(StatsPeriod.month, now);
    final h = highlightsFor([
      e(DateTime(2026, 12, 1, 9), Emotion.joy, 4), // 화
      e(DateTime(2026, 12, 3, 9), Emotion.sadness, -3), // 목
      e(DateTime(2026, 11, 28, 9), Emotion.joy, 1), // 토
    ], month);
    expect(h, contains('화요일에 기분이 가장 좋았어요.'));
    expect(h, hasLength(3));
  });

  test('모든 요일이 0 이하면 가장 좋았다고 하지 않고 덜 힘들었다고 한다', () {
    final month = StatsWindow.of(StatsPeriod.month, now);
    final h = highlightsFor([
      e(DateTime(2026, 12, 1, 9), Emotion.sadness, -1), // 화
      e(DateTime(2026, 12, 3, 9), Emotion.sadness, -3), // 목
      e(DateTime(2026, 11, 28, 9), Emotion.anger, -4), // 토
    ], month);
    expect(h, contains('화요일이 그나마 덜 힘들었어요.'));
    expect(h.any((s) => s.contains('가장 좋았어요')), isFalse);

    final zero = highlightsFor([
      e(DateTime(2026, 12, 1, 9), Emotion.joy, 0), // 화
      e(DateTime(2026, 12, 3, 9), Emotion.sadness, -3), // 목
      e(DateTime(2026, 11, 28, 9), Emotion.anger, -4), // 토
    ], month);
    expect(zero, contains('화요일이 그나마 덜 힘들었어요.'));
  });

  test('일기가 없으면 빈 목록', () {
    expect(highlightsFor(const [], week), isEmpty);
  });

  test('0.05 이상 차이면 비슷하다고 하지 않는다(추세 줄과 같은 기준)', () {
    final h = highlightsFor([
      e(DateTime(2026, 11, 25, 9), Emotion.joy, 1),
      e(DateTime(2026, 11, 26, 9), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 9), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 10), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 11), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 12), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 13), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 14), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 15), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 16), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 17), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 18), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 19), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 20), Emotion.joy, 1),
      e(DateTime(2026, 11, 27, 21), Emotion.neutral, 0),
      // 지난 주 평균 14/15 ≈ 0.933, 이번 주 1 → 차이 약 +0.067
      e(DateTime(2026, 12, 3, 9), Emotion.joy, 1),
    ], week);
    expect(h.first, '지난 기간보다 평균 감정 수치가 0.1점 올랐어요.');
  });
}

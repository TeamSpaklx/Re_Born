import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/analysis/home_summary_builder.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';

void main() {
  // 2026-11-26 목요일.
  final now = DateTime(2026, 11, 26, 20);
  var id = 0;
  Entry e(DateTime at, Emotion emotion, int intensity) => Entry(
    id: '${id++}',
    body: 'b',
    emotion: emotion,
    intensity: intensity,
    score: emotion.scoreFor(intensity),
    createdAt: at,
  );

  test('기록 완료 카드 요약: 오늘 가장 최근 감정·강도와 오늘 쓴 개수', () {
    final summary = buildHomeSummary(
      nickname: '규리',
      now: now,
      entries: [
        e(DateTime(2026, 11, 26, 9), Emotion.anxiety, 4),
        e(DateTime(2026, 11, 26, 19), Emotion.joy, 2),
        e(DateTime(2026, 11, 25, 21), Emotion.sadness, 3),
      ],
      todos: const [],
    );
    expect(summary.todayEmotion, Emotion.joy);
    expect(summary.todayIntensity, 2);
    expect(summary.todayCount, 2);
  });

  test('이번 주 막대 위 감정: 요일마다 그날 가장 최근 일기의 감정, 없는 날은 null', () {
    final summary = buildHomeSummary(
      nickname: '규리',
      now: now,
      entries: [
        e(DateTime(2026, 11, 23, 8), Emotion.neutral, 1), // 월
        e(DateTime(2026, 11, 23, 22), Emotion.love, 3), // 월(더 늦게)
        e(DateTime(2026, 11, 25, 21), Emotion.sadness, 3), // 수
        e(DateTime(2026, 11, 20, 21), Emotion.joy, 3), // 지난주 금
      ],
      todos: const [],
    );
    expect(summary.weeklyEmotion.dayEmotions, [
      Emotion.love,
      null,
      Emotion.sadness,
      null,
      null,
      null,
      null,
    ]);
    expect(summary.todayEmotion, isNull);
    expect(summary.todayCount, 0);
  });
}

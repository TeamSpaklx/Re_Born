import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/analysis/emotion_stats_builder.dart';
import 'package:reborn_app/features/analysis/factor_stats_builder.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';

void main() {
  final now = DateTime(2026, 11, 29, 12);
  var id = 0;
  Entry e(int daysAgo, int score, List<String> factors) => Entry(
    id: '${id++}',
    body: 'b',
    emotion: Emotion.neutral,
    intensity: 1,
    score: score,
    createdAt: DateTime(2026, 11, 29 - daysAgo, 9),
    factors: factors,
  );

  test('2번 이상 고른 요인만, 좋은 때는 평균 높은 순 · 힘든 때는 낮은 순', () {
    final stats = buildFactorStats(
      [
        e(0, 4, ['친구', '음식']),
        e(1, 2, ['친구']),
        e(2, -3, ['공부', '잠']),
        e(3, -1, ['공부']),
        e(4, 3, ['음식']),
        e(5, -5, ['돈']), // 한 번뿐이라 빠진다
      ],
      now,
      StatsPeriod.week,
    );

    expect(stats.best.map((s) => s.label), ['음식', '친구']);
    expect(stats.best.first.average, 3.5);
    expect(stats.best.first.count, 2);
    expect(stats.hard.map((s) => s.label), ['공부']);
    expect(stats.hard.single.average, -2);
  });

  test('기간 밖 일기는 세지 않는다', () {
    final stats = buildFactorStats(
      [
        e(1, 2, ['친구']),
        e(10, 4, ['친구']),
      ],
      now,
      StatsPeriod.week,
    );
    expect(stats.isEmpty, isTrue);

    final month = buildFactorStats(
      [
        e(1, 2, ['친구']),
        e(10, 4, ['친구']),
      ],
      now,
      StatsPeriod.month,
    );
    expect(month.best.single.average, 3);
  });

  test('평균 0인 요인은 어느 쪽에도 넣지 않는다', () {
    final stats = buildFactorStats(
      [
        e(0, 2, ['휴식']),
        e(1, -2, ['휴식']),
      ],
      now,
      StatsPeriod.week,
    );
    expect(stats.isEmpty, isTrue);
  });
}

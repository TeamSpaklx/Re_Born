import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_colors.dart';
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

  testWidgets('화면 읽기로 이전·다음 기간 버튼을 누를 수 있고, 막힌 다음 버튼은 누를 수 없다', (tester) async {
    final handle = tester.ensureSemantics();
    final taps = <String>[];
    final series = buildScoreSeries([e(DateTime(2026, 12, 3, 9))], window);
    Future<void> pump({required bool canNext}) => tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppColors.light]),
        home: Scaffold(
          body: AnalysisHeader(
            series: series,
            selected: null,
            onPrevious: () => taps.add('prev'),
            onNext: canNext ? () => taps.add('next') : null,
          ),
        ),
      ),
    );

    await pump(canNext: true);
    tester.semantics.tap(find.semantics.byLabel('이전 기간'));
    tester.semantics.tap(find.semantics.byLabel('다음 기간'));
    expect(taps, ['prev', 'next']);

    await pump(canNext: false);
    expect(
      tester.getSemantics(find.byKey(const Key('analysis-next'))),
      matchesSemantics(label: '다음 기간', isButton: true, hasEnabledState: true),
    );
    handle.dispose();
  });

  testWidgets('막대를 고른 동안에는 머리글 전체가 흐려지고 기간 버튼이 눌리지 않는다', (tester) async {
    final taps = <String>[];
    final series = buildScoreSeries([e(DateTime(2026, 12, 3, 9))], window);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppColors.light]),
        home: Scaffold(
          body: AnalysisHeader(
            series: series,
            selected: 5,
            onPrevious: () => taps.add('prev'),
            onNext: () => taps.add('next'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fade = find.byKey(const Key('analysis-header-text'));
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 0);
    expect(
      find.descendant(
        of: fade,
        matching: find.byKey(const Key('analysis-prev')),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('analysis-prev')),
      warnIfMissed: false,
    );
    expect(taps, isEmpty);
  });
}

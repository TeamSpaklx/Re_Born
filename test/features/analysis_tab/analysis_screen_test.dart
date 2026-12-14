import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/app.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/analysis/data/sample_data.dart';
import 'package:reborn_app/features/analysis/emotion_stats_builder.dart';
import 'package:reborn_app/features/entries/models/intensity_level.dart';
import 'package:reborn_app/shared/widgets/app_bottom_nav_bar.dart';
import 'package:reborn_app/app/data_providers.dart';
import '../../helpers/fakes.dart';

final fixedNow = DateTime(2026, 10, 22, 12);

void main() {
  final sample = buildSampleData(fixedNow).entries;

  group('감정 수치 통계 (순수 함수)', () {
    test('1주: 기간 안 일기만 세고, 날짜별 평균 점수를 오름차순으로', () {
      final stats = buildEmotionStats(
        sample,
        StatsWindow.of(StatsPeriod.week, fixedNow),
      );
      // 샘플 최근 일주일: 1·2·3·4·5일 전.
      expect(stats.entryCount, 5);
      expect(stats.daily.map((d) => d.date.day), [17, 18, 19, 20, 21]);
      expect(stats.daily.last.average, -3, reason: '어제: 슬픔 강도 3');
      expect(
        stats.levelCounts.keys,
        IntensityLevel.values,
        reason: '1~5단계가 모두 들어 있다',
      );
      expect(stats.levelCounts.values.reduce((a, b) => a + b), 5);
      expect(stats.recentFeedback, hasLength(5));
      expect(stats.recentFeedback.first.createdAt.day, 21, reason: '최근 것부터');
    });

    test('1달은 더 많은 일기를 포함한다', () {
      final week = buildEmotionStats(
        sample,
        StatsWindow.of(StatsPeriod.week, fixedNow),
      );
      final month = buildEmotionStats(
        sample,
        StatsWindow.of(StatsPeriod.month, fixedNow),
      );
      expect(month.entryCount, greaterThan(week.entryCount));
    });

    test('일기가 없으면 평균은 null', () {
      final stats = buildEmotionStats(
        const [],
        StatsWindow.of(StatsPeriod.week, fixedNow),
      );
      expect(stats.entryCount, 0);
      expect(stats.averageScore, isNull);
    });
  });

  testWidgets('분석 탭: 감정 수치 그래프·강도 분포·최근 AI 코멘트가 보이고 기간을 바꿀 수 있다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 2000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(
            FakeNotificationService(),
          ),
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: const RebornApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNavBar),
        matching: find.text('분석'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('emotion-score-chart')), findsOneWidget);
    expect(find.textContaining('일기 5개'), findsOneWidget);
    expect(find.byKey(const Key('intensity-distribution')), findsOneWidget);
    for (final l in IntensityLevel.values) {
      expect(find.text('${l.value} ${l.label}'), findsOneWidget);
    }
    final guideButton = find.byKey(const Key('analysis-intensity-guide'));
    await tester.ensureVisible(guideButton);
    await tester.pumpAndSettle();
    await tester.tap(guideButton);
    await tester.pumpAndSettle();
    expect(find.text('감정 강도 기준표'), findsOneWidget);
    for (final level in IntensityLevel.values) {
      expect(find.text(level.description), findsOneWidget);
    }
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('최근 AI 코멘트'), findsOneWidget);
    // 최근 1주: 공부·학교를 고른 날이 힘들었다(평균 −3.5).
    expect(find.byKey(const Key('factor-stats')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('factor-stats-hard')),
        matching: find.text('📚 공부'),
      ),
      findsOneWidget,
    );
    expect(find.text('평균 -3.5 · 2번'), findsNWidgets(2));
    // 막대는 가장 많은 단계 대비 비율만큼 실제로 채워진다(높이 10).
    final bars = IntensityLevel.values
        .map((l) => find.byKey(Key('level-bar-${l.value}')))
        .where((f) => f.evaluate().isNotEmpty);
    expect(bars, isNotEmpty);
    for (final bar in bars) {
      expect(tester.getSize(bar).height, 10);
    }
    expect(bars.any((b) => tester.getSize(b).width > 0), isTrue);

    // 맨 위로 돌아가 기간을 바꾼다(고정 상단 바 아래에 가리지 않게).
    await tester.dragFrom(const Offset(200, 600), const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1달'));
    await tester.pumpAndSettle();
    final month = buildEmotionStats(
      sample,
      StatsWindow.of(StatsPeriod.month, fixedNow),
    );
    expect(find.textContaining('일기 ${month.entryCount}개'), findsOneWidget);
  });

  Future<void> openAnalysis(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clockProvider.overrideWithValue(() => fixedNow)],
        child: const RebornApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNavBar),
        matching: find.text('분석'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inCard(Finder f) => find.descendant(
    of: find.byKey(const Key('emotion-score-card')),
    matching: f,
  );

  testWidgets('기간 4개가 보이고 6개월을 누르면 막대 26칸', (tester) async {
    await openAnalysis(tester);
    for (final p in StatsPeriod.values) {
      expect(find.text(p.label), findsOneWidget);
    }
    await tester.tap(find.text('6개월'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('score-bar-25')), findsOneWidget);
    expect(find.byKey(const Key('score-bar-26')), findsNothing);
  });

  testWidgets('막대를 누르면 툴팁에 그날 값이 뜨고 머리글은 흐려진다', (tester) async {
    await openAnalysis(tester);
    final tip = find.byKey(const Key('score-bar-tooltip'));
    double headerOpacity() => tester
        .widget<AnimatedOpacity>(find.byKey(const Key('analysis-header-text')))
        .opacity;
    expect(inCard(find.text('평균')), findsOneWidget);
    expect(tip, findsNothing);
    expect(headerOpacity(), 1);
    // 1주 창 10/16~10/22, 어제(10/21)는 5번 칸: 슬픔 강도 3 → −3.
    await tester.tap(inCard(find.byKey(const Key('score-bar-5'))));
    await tester.pumpAndSettle();
    expect(find.descendant(of: tip, matching: find.text('-3')), findsOneWidget);
    expect(
      find.descendant(of: tip, matching: find.text('10월 21일 (수) · 일기 1개')),
      findsOneWidget,
    );
    expect(headerOpacity(), 0);
    await tester.tap(inCard(find.byKey(const Key('score-bar-5'))));
    await tester.pumpAndSettle();
    expect(tip, findsNothing);
    expect(headerOpacity(), 1);
  });

  testWidgets('이전 버튼으로 지난 주, 다음 버튼으로 돌아온다', (tester) async {
    await openAnalysis(tester);
    final now = StatsWindow.of(StatsPeriod.week, fixedNow);
    expect(find.textContaining(now.rangeLabel), findsOneWidget);
    await tester.tap(find.byKey(const Key('analysis-next')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(now.rangeLabel),
      findsOneWidget,
      reason: '지금 주에서 다음은 비활성',
    );
    await tester.tap(find.byKey(const Key('analysis-prev')));
    await tester.pumpAndSettle();
    expect(find.textContaining(now.previous().rangeLabel), findsOneWidget);
    await tester.tap(find.byKey(const Key('analysis-next')));
    await tester.pumpAndSettle();
    expect(find.textContaining(now.rangeLabel), findsOneWidget);
  });

  testWidgets('달력 버튼을 누르면 바텀시트 달력이 열리고, 고른 날짜가 든 기간으로 간다', (tester) async {
    await openAnalysis(tester);
    await tester.tap(find.byKey(const Key('analysis-calendar')));
    await tester.pumpAndSettle();
    expect(find.text('날짜로 이동'), findsOneWidget);
    expect(find.text('2026년 10월'), findsOneWidget);

    // 달력을 밀어 9월로 가서 10일을 고른다.
    await tester.fling(
      find.byKey(const Key('month-grid')),
      const Offset(300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('day-2026-9-10')));
    await tester.pumpAndSettle();

    expect(find.text('날짜로 이동'), findsNothing, reason: '고르면 시트가 닫힌다');
    final picked = StatsWindow.containing(
      StatsPeriod.week,
      fixedNow,
      DateTime(2026, 9, 10),
    );
    expect(find.textContaining(picked.rangeLabel), findsOneWidget);
  });

  testWidgets('빈 기간에서도 이전·다음으로 움직일 수 있다', (tester) async {
    await openAnalysis(tester);
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byKey(const Key('analysis-prev')));
      await tester.pumpAndSettle();
    }
    expect(find.text('이 기간에 쓴 일기가 없어요'), findsOneWidget);
    expect(find.byKey(const Key('analysis-next')), findsOneWidget);
    await tester.tap(find.byKey(const Key('analysis-next')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        StatsWindow.of(StatsPeriod.week, fixedNow, offset: 9).rangeLabel,
      ),
      findsOneWidget,
    );
  });

  testWidgets('하이라이트와 추세가 보인다', (tester) async {
    await openAnalysis(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('analysis-highlights')),
        matching: find.textContaining('가장 자주 느낀 감정은'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('analysis-trend')), findsOneWidget);
  });

  testWidgets('1주에서는 요일별 감정 카드가 없고 1달에서는 있다', (tester) async {
    await openAnalysis(tester);
    expect(find.byKey(const Key('weekday-pattern')), findsNothing);
    await tester.tap(find.text('1달'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weekday-pattern')), findsOneWidget);
  });
}

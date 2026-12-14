import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_colors.dart';
import 'package:reborn_app/shared/widgets/score_bar_chart.dart';

/// 분석 탭 감정 수치 위아래 막대 그래프.
void main() {
  late List<int?> selections;

  Future<void> pump(
    WidgetTester tester,
    List<double?> values, {
    int? selected,
    bool reduceMotion = false,
  }) {
    selections = [];
    return tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppColors.light]),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Center(
            child: SizedBox(
              width: 300,
              child: ScoreBarChart(
                bars: [
                  for (var i = 0; i < values.length; i++)
                    ScoreBar(
                      label: '$i',
                      value: values[i],
                      semanticLabel: '막대 $i',
                    ),
                ],
                average: 1,
                selectedIndex: selected,
                onSelect: selections.add,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('누르면 onSelect(i), 선택된 막대를 다시 누르면 null', (tester) async {
    await pump(tester, [1, -2, 3]);
    await tester.tap(find.byKey(const Key('score-bar-1')));
    expect(selections, [1]);

    await pump(tester, [1, -2, 3], selected: 1);
    await tester.tap(find.byKey(const Key('score-bar-1')));
    expect(selections, [null]);
  });

  testWidgets('값 없는 칸은 누를 수 없다', (tester) async {
    await pump(tester, [1, null, 3]);
    await tester.tap(find.byKey(const Key('score-bar-1')));
    expect(selections, isEmpty);
  });

  testWidgets('값이 0인 막대도 선택된다', (tester) async {
    await pump(tester, [0, 0, 0]);
    await tester.tap(find.byKey(const Key('score-bar-2')));
    expect(selections, [2]);
  });

  testWidgets('가로로 끌면 지나간 칸이 차례로 선택된다', (tester) async {
    await pump(tester, [1, 2, 3]);
    final first = tester.getCenter(find.byKey(const Key('score-bar-0')));
    final last = tester.getCenter(find.byKey(const Key('score-bar-2')));
    final gesture = await tester.startGesture(first);
    await gesture.moveTo(first + const Offset(20, 0));
    final mid = tester.getCenter(find.byKey(const Key('score-bar-1')));
    await gesture.moveTo(mid);
    await gesture.moveTo(last);
    await gesture.up();
    expect(selections, [0, 1, 2]);
  });

  testWidgets('막대마다 접근성 이름이 있다', (tester) async {
    await pump(tester, [1, null]);
    expect(find.bySemanticsLabel('막대 0'), findsOneWidget);
    expect(find.bySemanticsLabel('막대 1'), findsOneWidget);
  });

  testWidgets('0점 막대는 기준선 위 둥근 알약으로 그려 기록 없는 칸과 구분된다', (tester) async {
    await pump(tester, [0.0, null], reduceMotion: true);
    expect(
      find.byKey(const Key('score-bar-chart-paint')),
      paints..something((name, args) {
        if (name != #drawRRect) return false;
        final r = args[0] as RRect;
        final paint = args[1] as Paint;
        return paint.color.toARGB32() == AppColors.light.iconMuted.toARGB32() &&
            r.height >= 6 &&
            r.tlRadiusY >= r.height / 2 - 0.01;
      }),
    );
  });

  testWidgets('처음엔 0에서 자라고, 움직임 줄이기면 바로 다 그린다', (tester) async {
    ScoreBarChartPainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byKey(const Key('score-bar-chart-paint')),
                )
                .painter!
            as ScoreBarChartPainter;

    await pump(tester, [1, 2]);
    expect(painter().progress, lessThan(1));
    await tester.pumpAndSettle();
    expect(painter().progress, 1);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, [1, 2], reduceMotion: true);
    expect(painter().progress, 1);
  });

  testWidgets('화면 읽기로 막대를 누를 수 있고, 값 없는 칸은 버튼이 아니다', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, [1, null]);
    expect(
      tester.getSemantics(find.byKey(const Key('score-bar-0'))),
      matchesSemantics(
        label: '막대 0',
        isButton: true,
        hasTapAction: true,
        hasSelectedState: true,
      ),
    );
    tester.semantics.tap(find.semantics.byLabel('막대 0'));
    expect(selections, [0]);
    expect(
      tester.getSemantics(find.byKey(const Key('score-bar-1'))),
      matchesSemantics(label: '막대 1', hasSelectedState: true),
    );
    handle.dispose();
  });

  Future<void> pumpTip(WidgetTester tester, {int? selected}) {
    const values = [1.0, -2.0, 3.0];
    return tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppColors.light]),
        home: Center(
          child: SizedBox(
            width: 300,
            child: ScoreBarChart(
              bars: [
                for (var i = 0; i < values.length; i++)
                  ScoreBar(
                    label: '$i',
                    value: values[i],
                    semanticLabel: '막대 $i',
                    tooltip: ScoreBarTooltip(
                      value: '${values[i]}',
                      unit: '점',
                      caption: '날짜 $i',
                    ),
                  ),
              ],
              selectedIndex: selected,
              onSelect: (_) {},
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('선택한 막대에만 값·날짜 툴팁이 뜬다', (tester) async {
    await pumpTip(tester);
    expect(find.byKey(const Key('score-bar-tooltip')), findsNothing);

    await pumpTip(tester, selected: 1);
    final tip = find.byKey(const Key('score-bar-tooltip'));
    expect(tip, findsOneWidget);
    expect(
      find.descendant(of: tip, matching: find.text('-2.0')),
      findsOneWidget,
    );
    expect(find.descendant(of: tip, matching: find.text('점')), findsOneWidget);
    expect(
      find.descendant(of: tip, matching: find.text('날짜 1')),
      findsOneWidget,
    );
  });

  testWidgets('툴팁은 그래프 위에 뜨고, 끝 막대여도 그래프 가로 안에 들어간다', (tester) async {
    for (final i in [0, 2]) {
      await pumpTip(tester, selected: i);
      final chart = tester.getRect(find.byType(ScoreBarChart));
      final tip = tester.getRect(find.byKey(const Key('score-bar-tooltip')));
      final bar = tester.getRect(find.byKey(Key('score-bar-$i')));
      expect(tip.bottom, lessThanOrEqualTo(chart.top + 0.01));
      expect(tip.left, greaterThanOrEqualTo(chart.left - 0.01));
      expect(tip.right, lessThanOrEqualTo(chart.right + 0.01));
      expect(tip.left, lessThanOrEqualTo(bar.center.dx));
      expect(tip.right, greaterThanOrEqualTo(bar.center.dx));
    }
  });
}

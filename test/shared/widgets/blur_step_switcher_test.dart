import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_motion.dart';
import 'package:reborn_app/app/theme/spring_curve.dart';
import 'package:reborn_app/shared/widgets/blur_step_switcher.dart';

/// 단계 전환: 나가는 단계는 블러로 짧게 사라지고, 들어오는 단계는 늦게 시작해 블러가 걷히며 맺힌다.
void main() {
  group('SpringCurve', () {
    const curve = SpringCurve(
      response: 0.35,
      duration: Duration(milliseconds: 336),
    );

    test('0에서 시작해 1에서 끝나고, 튕김 없이 늘기만 한다', () {
      expect(curve.transform(0), 0);
      expect(curve.transform(1), closeTo(1, 1e-9));
      var prev = 0.0;
      for (var i = 1; i <= 100; i++) {
        final v = curve.transform(i / 100);
        expect(v, greaterThanOrEqualTo(prev));
        expect(v, lessThanOrEqualTo(1 + 1e-9));
        prev = v;
      }
    });
  });

  late int step;
  late int direction;
  late StateSetter rebuild;

  Future<void> pump(WidgetTester tester, {bool reduceMotion = false}) {
    step = 0;
    direction = 1;
    return tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Center(
                child: BlurStepSwitcher(
                  stepKey: step,
                  direction: direction,
                  child: SizedBox(
                    width: 200,
                    height: 100,
                    child: GestureDetector(
                      key: Key('tap-$step'),
                      behavior: HitTestBehavior.opaque,
                      child: Text('단계 $step'),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> goTo(WidgetTester tester, int next) async {
    rebuild(() {
      direction = next > step ? 1 : -1;
      step = next;
    });
    await tester.pump(); // 전환 시작 프레임
  }

  /// [text]를 감싼 가장 가까운 Opacity·ImageFiltered·Transform 값.
  double opacityOf(WidgetTester tester, String text) => tester
      .widget<Opacity>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Opacity))
            .first,
      )
      .opacity;

  ImageFiltered filterOf(WidgetTester tester, String text) =>
      tester.widget<ImageFiltered>(
        find
            .ancestor(of: find.text(text), matching: find.byType(ImageFiltered))
            .first,
      );

  double dxOf(WidgetTester tester, String text) => tester
      .widget<Transform>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Transform))
            .first,
      )
      .transform
      .getTranslation()
      .x;

  int ms(double fraction) =>
      (AppMotion.stepTransition.inMilliseconds * fraction).round();

  testWidgets('초반엔 나가는 단계만 보이고, 들어오는 단계는 늦게 시작해 끝엔 혼자 남는다', (tester) async {
    await pump(tester);
    await goTo(tester, 1);

    // 들어오기 시작 전(stepInStart 이전): 들어오는 단계는 아직 투명.
    await tester.pump(Duration(milliseconds: ms(AppMotion.stepInStart) - 20));
    expect(opacityOf(tester, '단계 1'), 0);
    expect(opacityOf(tester, '단계 0'), greaterThan(0));

    // 나가기가 끝난 뒤(stepOutEnd 이후): 나가는 단계는 사라지고 들어오는 단계가 보인다.
    await tester.pump(Duration(milliseconds: ms(AppMotion.stepOutEnd) + 10));
    expect(opacityOf(tester, '단계 0'), 0);
    expect(opacityOf(tester, '단계 1'), greaterThan(0));

    await tester.pumpAndSettle();
    expect(find.text('단계 0'), findsNothing);
    expect(opacityOf(tester, '단계 1'), 1);
  });

  testWidgets('누르는 즉시 나가기 시작한다(처음 몇 프레임에 이미 흐려짐)', (tester) async {
    await pump(tester);
    await goTo(tester, 1);
    await tester.pump(const Duration(milliseconds: 30));
    expect(opacityOf(tester, '단계 0'), lessThan(0.7));
    await tester.pumpAndSettle();
  });

  testWidgets('delay를 주면 같은 때 시작한 것보다 늦게 들어온다(제목 → 본문 순서)', (tester) async {
    var s = 0;
    late StateSetter set;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return Column(
              children: [
                BlurStepSwitcher(
                  stepKey: s,
                  direction: 1,
                  child: Text('제목 $s'),
                ),
                BlurStepSwitcher(
                  stepKey: s,
                  direction: 1,
                  delay: AppMotion.stepStagger,
                  child: Text('본문 $s'),
                ),
              ],
            );
          },
        ),
      ),
    );
    set(() => s = 1);
    await tester.pump();
    await tester.pump(Duration(milliseconds: ms(AppMotion.stepInStart) + 30));
    expect(opacityOf(tester, '제목 1'), greaterThan(opacityOf(tester, '본문 1')));
    await tester.pumpAndSettle();
    expect(opacityOf(tester, '본문 1'), 1);
  });

  testWidgets('전환 중에만 블러가 켜지고, 끝나면 꺼진다', (tester) async {
    await pump(tester);
    expect(filterOf(tester, '단계 0').enabled, isFalse);

    await goTo(tester, 1);
    await tester.pump(Duration(milliseconds: ms(0.1)));
    expect(filterOf(tester, '단계 0').enabled, isTrue, reason: '나가는 단계가 녹는 중');

    await tester.pumpAndSettle();
    expect(filterOf(tester, '단계 1').enabled, isFalse);
  });

  testWidgets('앞으로는 오른쪽에서, 뒤로는 왼쪽에서 들어온다', (tester) async {
    await pump(tester);
    await goTo(tester, 1);
    await tester.pump(Duration(milliseconds: ms(AppMotion.stepInStart) + 20));
    expect(dxOf(tester, '단계 1'), greaterThan(0));
    expect(dxOf(tester, '단계 0'), lessThan(0), reason: '나가는 쪽은 왼쪽으로');
    await tester.pumpAndSettle();
    expect(dxOf(tester, '단계 1'), closeTo(0, 0.5));

    await goTo(tester, 0);
    await tester.pump(Duration(milliseconds: ms(AppMotion.stepInStart) + 20));
    expect(dxOf(tester, '단계 0'), lessThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('움직임 줄이기면 이동·블러 없이 짧은 페이드만', (tester) async {
    await pump(tester, reduceMotion: true);
    await goTo(tester, 1);
    await tester.pump(const Duration(milliseconds: 60));
    expect(dxOf(tester, '단계 1'), 0);
    expect(filterOf(tester, '단계 1').enabled, isFalse);
    expect(opacityOf(tester, '단계 1'), inExclusiveRange(0, 1));
    await tester.pump(AppMotion.stepFadeReduced);
    await tester.pumpAndSettle();
    expect(find.text('단계 0'), findsNothing);
  });

  testWidgets('나가는 단계는 눌리지 않는다', (tester) async {
    await pump(tester);
    await goTo(tester, 1);
    await tester.pump(const Duration(milliseconds: 30));
    final ignore = tester.widget<IgnorePointer>(
      find
          .ancestor(of: find.text('단계 0'), matching: find.byType(IgnorePointer))
          .first,
    );
    expect(ignore.ignoring, isTrue);
    await tester.pumpAndSettle();
  });
}

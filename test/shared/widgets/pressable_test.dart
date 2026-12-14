import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_motion.dart';
import 'package:reborn_app/shared/widgets/pressable.dart';

/// 눌림 반응(docs/DESIGN_SYSTEM.md 원칙 5): 닿는 순간, 스프링, 크기에 맞춘 배율.
void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool reduceMotion = false,
  }) => tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: child),
      ),
    ),
  );

  Widget box({
    Key key = const Key('box'),
    double width = 300,
    double height = 60,
    PressFeedback feedback = PressFeedback.scale,
    VoidCallback? onTap,
  }) => Pressable(
    key: key,
    onTap: onTap ?? () {},
    feedback: feedback,
    child: SizedBox(width: width, height: height),
  );

  /// 포인터 이벤트로 시작한 스프링은 다음 프레임부터 흐르므로, 짧은 프레임 하나를 먼저 보낸다.
  Future<void> settleInto(WidgetTester tester, Duration d) async {
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(d);
  }

  double scaleOf(WidgetTester tester, [Key key = const Key('box')]) {
    final t = tester.widget<Transform>(
      find.descendant(of: find.byKey(key), matching: find.byType(Transform)),
    );
    return t.transform.storage[0]; // x축 배율(Transform.scale은 z축을 1로 둔다)
  }

  double opacityOf(WidgetTester tester, [Key key = const Key('box')]) => tester
      .widget<Opacity>(
        find.descendant(of: find.byKey(key), matching: find.byType(Opacity)),
      )
      .opacity;

  test('배율: 큰 요소는 덜, 작은 요소는 더 줄고, 범위 안에 있다', () {
    final big = Pressable.scaleFor(const Size(350, 60));
    final small = Pressable.scaleFor(const Size(60, 36));
    expect(big, greaterThan(small));
    expect(
      big,
      inInclusiveRange(AppMotion.pressScaleMin, AppMotion.pressScaleMax),
    );
    expect(small, AppMotion.pressScaleMin);
  });

  testWidgets('닿는 순간(100ms를 기다리지 않고) 줄어들고, 떼면 돌아오며 onTap이 한 번', (tester) async {
    var taps = 0;
    await pump(tester, box(onTap: () => taps++));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('box'))),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(scaleOf(tester), lessThan(1));
    expect(opacityOf(tester), lessThan(1));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(scaleOf(tester), closeTo(1, 1e-3));
    expect(opacityOf(tester), closeTo(1, 1e-3));
    expect(taps, 1);
  });

  testWidgets('fade는 줄지 않고 흐려지기만, none은 아무 변화 없음', (tester) async {
    await pump(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          box(key: const Key('fade'), feedback: PressFeedback.fade),
          box(key: const Key('none'), feedback: PressFeedback.none),
        ],
      ),
    );

    for (final key in [const Key('fade'), const Key('none')]) {
      final g = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await settleInto(tester, const Duration(milliseconds: 100));
      expect(scaleOf(tester, key), 1);
      if (key == const Key('fade')) {
        expect(opacityOf(tester, key), lessThan(1));
      } else {
        expect(opacityOf(tester, key), 1);
      }
      await g.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('움직임 줄이기면 줄지 않고 흐려지기만', (tester) async {
    await pump(tester, box(), reduceMotion: true);
    final g = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('box'))),
    );
    await settleInto(tester, const Duration(milliseconds: 100));
    expect(scaleOf(tester), 1);
    expect(opacityOf(tester), lessThan(1));
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('누른 채 스크롤하면 onTap 없이 원래대로 돌아온다', (tester) async {
    var taps = 0;
    await pump(
      tester,
      SizedBox(
        height: 400,
        child: ListView(
          children: [
            box(onTap: () => taps++),
            const SizedBox(height: 800),
          ],
        ),
      ),
    );
    final g = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('box'))),
    );
    final state = tester.state<PressableState>(find.byKey(const Key('box')));
    await settleInto(tester, const Duration(milliseconds: 16));
    expect(state.amount, greaterThan(0), reason: '닿자마자 눌림 시작');
    // 박스가 화면에 남을 만큼만 스크롤한다.
    await g.moveBy(const Offset(0, -20));
    await g.moveBy(const Offset(0, -20));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();

    expect(taps, 0);
    expect(scaleOf(tester), closeTo(1, 1e-3));
  });

  testWidgets('놓이는 도중 다시 누르면 지금 값에서 이어진다(0으로 튀지 않음)', (tester) async {
    await pump(tester, box());
    final center = tester.getCenter(find.byKey(const Key('box')));
    final state = tester.state<PressableState>(find.byKey(const Key('box')));

    final g1 = await tester.startGesture(center);
    await settleInto(tester, const Duration(milliseconds: 200));
    await g1.up();
    await settleInto(tester, const Duration(milliseconds: 30));
    final midway = state.amount;
    expect(midway, inExclusiveRange(0, 1), reason: '돌아오는 중');

    final g2 = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.amount, greaterThanOrEqualTo(midway - 0.05));
    await g2.up();
    await tester.pumpAndSettle();
  });

  testWidgets('onTap이 없으면 반응하지 않는다', (tester) async {
    await pump(
      tester,
      const Pressable(
        key: Key('box'),
        onTap: null,
        child: SizedBox(width: 300, height: 60),
      ),
    );
    final g = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('box'))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(scaleOf(tester), 1);
    await g.up();
  });

  testWidgets('누른 채로 위젯이 사라진 뒤 손을 떼도 오류가 없다', (tester) async {
    await pump(tester, box());
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('box'))),
    );
    await settleInto(tester, const Duration(milliseconds: 50)); // 눌림 스프링이 흐르는 중

    // 누르는 동안 다른 위젯으로 바뀐다(예: 담은 제안 카드가 다음 제안으로 바뀜).
    await pump(tester, const SizedBox(width: 300, height: 60));
    await gesture.up();
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}

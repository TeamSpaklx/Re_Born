import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_motion.dart';
import 'package:reborn_app/app/theme/app_theme.dart';
import 'package:reborn_app/shared/widgets/cta_button.dart';

void main() {
  late List<Object?> haptics;

  setUp(() {
    haptics = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pump(
    WidgetTester tester, {
    VoidCallback? onPressed,
    bool reduceMotion = false,
  }) => tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: CtaButton(label: '다음', height: 60, onPressed: onPressed),
            ),
          ),
        ),
      ),
    ),
  );

  double buttonX(WidgetTester tester) => tester.getTopLeft(find.text('다음')).dx;

  testWidgets('비활성 버튼을 누르면 좌우로 흔들렸다가 제자리로 오고, 오류 햅틱이 울린다', (tester) async {
    await pump(tester);
    final rest = buttonX(tester);

    await tester.tap(find.text('다음'));
    await tester.pump();
    expect(haptics, ['HapticFeedbackType.errorNotification']);

    final seen = <double>{};
    for (var i = 0; i < 8; i++) {
      await tester.pump(AppMotion.shake ~/ 10);
      seen.add(buttonX(tester) - rest);
    }
    expect(seen.any((dx) => dx > 1), isTrue, reason: '오른쪽으로 움직였다');
    expect(seen.any((dx) => dx < -1), isTrue, reason: '왼쪽으로 움직였다');

    await tester.pumpAndSettle();
    expect(buttonX(tester), rest);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('움직임 줄이기 설정이면 흔들지 않고 햅틱만 울린다', (tester) async {
    await pump(tester, reduceMotion: true);
    final rest = buttonX(tester);

    await tester.tap(find.text('다음'));
    await tester.pump(AppMotion.shake ~/ 4);

    expect(buttonX(tester), rest);
    expect(haptics, ['HapticFeedbackType.errorNotification']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('활성 버튼은 흔들지 않고 누름 햅틱과 동작만', (tester) async {
    var taps = 0;
    await pump(tester, onPressed: () => taps++);
    final rest = buttonX(tester);

    await tester.tap(find.text('다음'));
    await tester.pump(AppMotion.shake ~/ 4);

    expect(taps, 1);
    expect(buttonX(tester), rest);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

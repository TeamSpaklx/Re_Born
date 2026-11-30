import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_theme.dart';
import 'package:reborn_app/features/home/models/greeting_pool.dart';
import 'package:reborn_app/features/home/presentation/widgets/home_greeting.dart';

void main() {
  Future<void> pumpGreeting(
    WidgetTester tester, {
    bool reduceMotion = false,
    int revision = 0,
  }) => tester.pumpWidget(
    ProviderScope(
      overrides: [greetingIndexProvider.overrideWithValue(0)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: HomeGreeting(
            today: DateTime(2026, 11, 29),
            nickname: '리본🐱',
            revision: revision,
          ),
        ),
      ),
    ),
  );

  testWidgets('진입 시 한 번 재생하고 레이아웃·전체 문장 접근성을 유지한다', (tester) async {
    await pumpGreeting(tester);
    final text = find.text(GreetingPool.format(0, '리본🐱'));
    final rect = tester.getRect(text);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getRect(text), rect);
    expect(
      find.bySemanticsLabel(GreetingPool.format(0, '리본🐱')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    await pumpGreeting(tester);
    expect(tester.hasRunningAnimations, isFalse, reason: '재빌드에는 반복하지 않는다');
    expect(tester.takeException(), isNull);
  });

  testWidgets('동작 줄이기에서는 즉시 표시하고 새로고침 때 문구만 바꾼다', (tester) async {
    await pumpGreeting(tester, reduceMotion: true);
    expect(tester.hasRunningAnimations, isFalse);
    await pumpGreeting(tester, reduceMotion: true, revision: 1);
    expect(find.text(GreetingPool.format(0, '리본🐱')), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });
}

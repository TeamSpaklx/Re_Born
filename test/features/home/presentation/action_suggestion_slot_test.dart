import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_motion.dart';
import 'package:reborn_app/features/home/presentation/widgets/action_suggestion_card.dart';

void main() {
  Future<void> show(WidgetTester tester, String id) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ActionSuggestionSlot(
          child: SizedBox(key: ValueKey(id), width: 100, height: 90),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }

  testWidgets('빠르게 담아 같은 카드가 사라지는 중에 이 자리로 다시 와도 키가 겹치지 않는다', (tester) async {
    // 빠르게 담으면 한 칸의 카드가 a → b → a → c → a처럼 잠깐 사이에 오간다.
    for (final id in ['a', 'b', 'a', 'c', 'a', 'b', 'a']) {
      await show(tester, id);
      expect(tester.takeException(), isNull, reason: id);
    }

    await tester.pump(AppMotion.normal);
    expect(find.byKey(const ValueKey('a')), findsOneWidget);
    expect(find.byKey(const ValueKey('b')), findsNothing);
  });
}

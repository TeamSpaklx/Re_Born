import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/shared/widgets/success_burst.dart';

void main() {
  Future<int> pumpBurst(WidgetTester tester, {required bool reduce}) async {
    var played = 0;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: SuccessBurst(onPlayed: () => played++)),
        ),
      ),
    );
    // Lottie 파일은 비동기로 읽힌다.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    return played;
  }

  testWidgets('동작 줄이기면 바로 완성된 체크(재생 끝)로 보인다', (tester) async {
    final played = await pumpBurst(tester, reduce: true);
    expect(played, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('평소에는 한 번 재생하고 끝나면 알린다', (tester) async {
    var played = await pumpBurst(tester, reduce: false);
    expect(played, 0, reason: '아직 재생 중');
    await tester.pumpAndSettle();
    expect(find.byType(SuccessBurst), findsOneWidget);
    expect(find.bySemanticsLabel('저장했어요'), findsOneWidget);
  });
}

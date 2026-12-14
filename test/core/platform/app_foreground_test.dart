import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/core/platform/app_foreground.dart';

/// 기기 알림을 띄울지 정하는 "앱이 앞에 있다" 판단.
/// iOS 제어 센터·전화처럼 잠깐 비활성(inactive)인 동안은 앞으로 보아 토스트만 띄운다
/// (기기 알림까지 띄우면 같은 소식이 두 번 보인다).
void main() {
  testWidgets('resumed·inactive는 앞, hidden·paused는 뒤로 본다', (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final inForeground = c.read(appInForegroundProvider);
    final cases = {
      AppLifecycleState.resumed: true,
      AppLifecycleState.inactive: true,
      AppLifecycleState.hidden: false,
      AppLifecycleState.paused: false,
    };
    // 상태는 정해진 순서로만 바뀌므로 resumed → inactive → hidden → paused 순서로 넘긴다.
    for (final MapEntry(key: state, value: expected) in cases.entries) {
      tester.binding.handleAppLifecycleStateChanged(state);
      expect(inForeground(), expected, reason: '$state');
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
}

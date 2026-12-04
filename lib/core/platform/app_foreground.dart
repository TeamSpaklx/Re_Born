import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 사용자가 지금 앱을 보고 있는지(앱이 앞에 있는지). 테스트에서 바꿔 끼운다.
/// iOS 제어 센터·전화처럼 잠깐 비활성(inactive)인 동안도 앞으로 본다: 그때 기기 알림까지 띄우면
/// 앱 안 토스트와 같은 소식이 두 번 보인다. 화면에서 사라진(hidden·paused·detached) 때만 뒤로 본다.
final appInForegroundProvider = Provider<bool Function()>(
  (ref) =>
      () => switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => false,
        _ => true,
      },
);

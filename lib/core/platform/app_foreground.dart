import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 사용자가 지금 앱을 보고 있는지(앱이 앞에 있는지). 테스트에서 바꿔 끼운다.
final appInForegroundProvider = Provider<bool Function()>(
  (ref) => () =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
);

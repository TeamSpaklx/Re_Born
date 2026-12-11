import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/router.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../todos/presentation/todos_providers.dart';

/// 기기 알림(AI 코멘트 도착)을 누르면 그 일기 상세를 연다(SPEC F-10 "탭 → 화면 이동").
/// 앱이 켜져 있을 때 누른 것과, 알림을 눌러 앱이 처음 켜진 것을 모두 받는다.
/// 로그아웃 상태면 열지 않는다(라우터에 로그인 리다이렉트가 없어 여기서 막는다).
/// 앱 잠금이 켜져 있으면 상세는 잠금 화면 아래에 열리고, 잠금을 풀어야 보인다.
class NotificationTapRouter extends ConsumerStatefulWidget {
  const NotificationTapRouter({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationTapRouter> createState() =>
      _NotificationTapRouterState();
}

class _NotificationTapRouterState extends ConsumerState<NotificationTapRouter> {
  StreamSubscription<String>? _sub;

  /// 스플래시가 넘어가기를 기다리는 라우터 리스너(dispose에서 뗀다).
  VoidCallback? _splashListener;

  @override
  void initState() {
    super.initState();
    final service = ref.read(notificationServiceProvider);
    _sub = service.openedEntryIds.listen(_open);
    // 지난 실행에서 예약됐지만 지금 저장소에 없는 할 일의 알림을 정리한다.
    unawaited(ref.read(todoActionsProvider).restoreReminders());
    service.launchEntryId().then((id) {
      if (id == null || !mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openAfterSplash(id);
      });
    });
  }

  /// 앱이 막 켜졌으면 스플래시가 `go`로 다음 화면을 정하므로, 그 뒤에 연다
  /// (먼저 열면 스플래시의 `go`가 상세를 지운다).
  void _openAfterSplash(String entryId) {
    final router = ref.read(routerProvider);
    bool onSplash() =>
        router.routerDelegate.currentConfiguration.uri.path == AppRoutes.splash;
    if (!onSplash()) return _open(entryId);
    _removeSplashListener();
    void listener() {
      if (onSplash()) return;
      _removeSplashListener();
      if (mounted) _open(entryId);
    }

    _splashListener = listener;
    router.routerDelegate.addListener(listener);
  }

  void _removeSplashListener() {
    final listener = _splashListener;
    if (listener == null) return;
    ref.read(routerProvider).routerDelegate.removeListener(listener);
    _splashListener = null;
  }

  void _open(String entryId) {
    if (ref.read(sessionProvider) == null) return;
    final router = ref.read(routerProvider);
    final detail = AppRoutes.recordDetail(entryId);
    // 같은 일기 상세가 이미 맨 위에 있으면 하나 더 쌓지 않는다.
    if (router.state.matchedLocation == detail) return;
    router.push(detail);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _removeSplashListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

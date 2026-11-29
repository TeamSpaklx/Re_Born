import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../settings/presentation/settings_providers.dart';

/// 방금 AI 코멘트가 도착한 일기(같은 일기가 다시 와도 알 수 있게 순번을 붙인다).
typedef FeedbackArrivalEvent = ({String entryId, int seq});

/// AI 코멘트 도착 알림. `RecordActions`가 코멘트를 받으면 [arrived]를 부른다.
class FeedbackArrival extends Notifier<FeedbackArrivalEvent?> {
  var _seq = 0;

  @override
  FeedbackArrivalEvent? build() => null;

  void arrived(String entryId) => state = (entryId: entryId, seq: ++_seq);
}

final feedbackArrivalProvider =
    NotifierProvider<FeedbackArrival, FeedbackArrivalEvent?>(
      FeedbackArrival.new,
    );

/// 코멘트가 도착했을 때 그 일기를 보고 있지 않으면 "AI 코멘트가 도착했어요 · 보기" 토스트를 띄운다.
/// 결과 화면·상세에서 보고 있으면 카드가 바로 바뀌므로 띄우지 않는다. 알림 설정에서 AI 코멘트를 끄면 띄우지 않는다.
/// 하단 탭 틀([MainShell])을 감싸서 앱 어디에 있든 받는다.
class FeedbackArrivalToaster extends ConsumerWidget {
  const FeedbackArrivalToaster({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(feedbackArrivalProvider, (previous, event) {
      if (event == null) return;
      final settings = ref.read(settingsProvider).value;
      if (settings != null && !settings.notifications.aiComment) return;
      final router = GoRouter.of(context);
      // 맨 위 화면의 주소(push로 쌓은 결과·상세 화면 포함). 기본 uri에는 push한 화면이 빠진다.
      final config = router.routerDelegate.currentConfiguration;
      final top = config.isEmpty ? '' : config.last.matchedLocation;
      if (top.startsWith(AppRoutes.recordDetail(event.entryId))) return;
      showAppToast(
        context,
        'AI 코멘트가 도착했어요',
        success: true,
        actionLabel: '보기',
        onAction: () => router.push(AppRoutes.recordDetail(event.entryId)),
      );
    });
    return child;
  }
}

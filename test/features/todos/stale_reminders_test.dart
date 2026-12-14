import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/core/platform/notification_service.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/notifications/presentation/notification_tap_router.dart';
import 'package:reborn_app/features/todos/presentation/todos_providers.dart';

import '../../helpers/fakes.dart';

/// 할 일 저장소는 메모리라 앱을 껐다 켜면 할 일이 사라지는데, OS에 걸린 알림은 남는다.
/// 앱이 켜질 때 남은 할 일 알림을 지우고 지금 있는 할 일만 다시 예약해야 한다.
void main() {
  final now = DateTime(2026, 10, 22, 12);

  test('todo 알림 id만 할 일 알림으로 본다', () {
    expect(isTodoNotificationId(todoNotificationId('t1')), isTrue);
    expect(isTodoNotificationId(aiCommentNotificationId('e1')), isFalse);
    expect(isTodoNotificationId(1), isFalse, reason: '기록 리마인드');
    expect(isTodoNotificationId(99), isFalse, reason: '테스트 알림');
  });

  test('restoreReminders: 저장소에 없는 할 일 알림은 지우고 있는 할 일은 다시 예약한다', () async {
    final service = FakeNotificationService();
    await service.requestPermission();
    final container = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(service),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    final actions = container.read(todoActionsProvider);
    final kept = await actions.add(
      title: '남는 할 일',
      now: now,
      remindAt: DateTime(2026, 10, 22, 15),
    );
    // 지난 실행에서 예약됐지만 지금 저장소에는 없는 할 일.
    service.todoReminders['gone'] = (
      title: '사라진 할 일',
      at: DateTime(2026, 10, 23, 9),
    );

    await actions.restoreReminders();

    expect(service.todoReminders.keys, [kept.id]);
  });

  testWidgets('앱이 켜지면(NotificationTapRouter) 남은 할 일 알림을 정리한다', (tester) async {
    final service = FakeNotificationService();
    await service.requestPermission();
    service.todoReminders['gone'] = (
      title: '사라진 할 일',
      at: DateTime(2026, 10, 23, 9),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(service),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const NotificationTapRouter(child: SizedBox()),
      ),
    );
    await tester.pumpAndSettle();

    expect(service.cancelAllTodoCalls, 1);
    expect(service.todoReminders, isNot(contains('gone')));
  });
}

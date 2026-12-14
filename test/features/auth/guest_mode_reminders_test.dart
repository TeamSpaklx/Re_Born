import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/guest_mode.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/auth/data/in_memory_auth_repository.dart';
import 'package:reborn_app/features/auth/presentation/auth_providers.dart';
import 'package:reborn_app/features/todos/presentation/todos_providers.dart';

import '../../helpers/fakes.dart';

/// 둘러보기 ↔ 로그인으로 저장소가 바뀔 때, 떠나는 쪽 할 일의 기기 알림이 남지 않아야 한다.
void main() {
  final now = DateTime(2026, 10, 22, 12);
  late FakeNotificationService service;
  late ProviderContainer container;

  setUp(() async {
    service = FakeNotificationService();
    await service.requestPermission();
    container = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(service),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<String> addTimedTodo() async {
    final todo = await container
        .read(todoActionsProvider)
        .add(title: '둘러보기 할 일', now: now, remindAt: DateTime(2026, 10, 22, 15));
    expect(service.todoReminders, contains(todo.id));
    return todo.id;
  }

  test('둘러보기에서 시각을 정한 할 일은 로그인하면 알림이 취소된다', () async {
    await container.read(authActionsProvider).browseAsGuest();
    expect(container.read(guestModeProvider), isTrue);
    final id = await addTimedTodo();

    await container
        .read(authActionsProvider)
        .signIn(
          InMemoryAuthRepository.demoEmail,
          InMemoryAuthRepository.demoPassword,
        );

    expect(container.read(guestModeProvider), isFalse);
    expect(service.todoReminders, isNot(contains(id)));
  });

  test('둘러보기에서 로그아웃(로그인 화면으로)해도 알림이 취소된다', () async {
    await container.read(authActionsProvider).browseAsGuest();
    final id = await addTimedTodo();

    await container.read(authActionsProvider).signOut();

    expect(service.todoReminders, isNot(contains(id)));
  });

  test('로그인 상태 할 일의 알림은 둘러보기로 바꾸면 취소된다', () async {
    final id = await addTimedTodo();

    await container.read(authActionsProvider).browseAsGuest();

    expect(service.todoReminders, isNot(contains(id)));
  });

  test('계정을 삭제하면 할 일 알림도 모두 취소된다', () async {
    await container
        .read(authActionsProvider)
        .signIn(
          InMemoryAuthRepository.demoEmail,
          InMemoryAuthRepository.demoPassword,
        );
    final id = await addTimedTodo();

    await container
        .read(authActionsProvider)
        .deleteAccount(InMemoryAuthRepository.demoPassword);

    expect(service.todoReminders, isEmpty);
    expect(service.todoReminders, isNot(contains(id)));
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/data_revision.dart';
import '../../../core/providers/clock_provider.dart';
import '../../security/presentation/app_lock_controller.dart';
import '../../notifications/data/reminder_epoch.dart';
import '../models/todo.dart';

/// 체크리스트(최근 것이 먼저). 데이터가 바뀌면 다시 불러온다.
final todosProvider = FutureProvider<List<Todo>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(todosRepositoryProvider).list();
});

/// 체크리스트 추가·체크·고치기·삭제. 저장에 실패하면 예외가 그대로 나가고 화면 상태는 바뀌지 않는다(원래대로 유지).
class TodoActions {
  TodoActions(this._ref);

  final Ref _ref;

  Future<Todo> add({
    required String title,
    TodoSource source = TodoSource.manual,
    String? entryId,
    required DateTime now,
    DateTime? remindAt,
  }) async {
    final todo = await _ref
        .read(todosRepositoryProvider)
        .create(
          title: title.trim(),
          createdAt: now,
          source: source,
          entryId: entryId,
          remindAt: remindAt,
        );
    _ref.read(dataRevisionProvider.notifier).bump();
    await _syncReminder(todo);
    return todo;
  }

  Future<void> setDone(Todo todo, bool done, DateTime now) async {
    final updated = todo.copyWith(done: done, doneAt: done ? now : null);
    await _ref.read(todosRepositoryProvider).update(updated);
    _ref.read(dataRevisionProvider.notifier).bump();
    await _syncReminder(updated);
  }

  /// 제목 고치기(앞뒤 공백 제거). 체크 상태·완료 시각은 그대로 둔다. 시각 알림 문구도 새 제목으로 바꾼다.
  Future<void> rename(Todo todo, String title) async {
    final updated = todo.copyWith(title: title.trim());
    await _ref.read(todosRepositoryProvider).update(updated);
    _ref.read(dataRevisionProvider.notifier).bump();
    await _syncReminder(updated);
  }

  /// 할 일 시각을 바꾸거나([at]) 지운다(null).
  Future<void> setRemindAt(Todo todo, DateTime? at) async {
    final updated = at == null
        ? todo.copyWith(clearRemindAt: true)
        : todo.copyWith(remindAt: at);
    await _ref.read(todosRepositoryProvider).update(updated);
    _ref.read(dataRevisionProvider.notifier).bump();
    await _syncReminder(updated);
  }

  Future<void> delete(String id) async {
    await _ref.read(todosRepositoryProvider).delete(id);
    _ref.read(dataRevisionProvider.notifier).bump();
    await _cancel(id);
  }

  /// 시각을 고를 때 기기 알림 권한을 확인한다(없으면 OS에 묻는다). 체크리스트 알림이 꺼져 있으면 묻지 않고 false.
  Future<bool> ensureReminderPermission() async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).get();
      if (!settings.notifications.todoReminder) return false;
      final service = _ref.read(notificationServiceProvider);
      return await service.hasPermission() ||
          await _ref
              .read(appLockControllerProvider.notifier)
              .suspendWhile(service.requestPermission);
    } catch (_) {
      return false;
    }
  }

  /// 체크리스트 알림을 켜거나 끌 때: 남은 할 일의 예약을 모두 다시 맞춘다.
  /// [since] 세대가 지나면(그 사이 로그아웃 등) 그만둔다.
  Future<void> syncAllReminders({int? since}) async {
    final epoch = _ref.read(reminderEpochProvider);
    final started = since ?? epoch.current;
    for (final todo in await _ref.read(todosRepositoryProvider).list()) {
      if (epoch.isStale(started)) return;
      await _syncReminder(todo, since: started);
    }
  }

  /// 앱이 켜질 때: OS에 남은 할 일 알림을 모두 지우고, 지금 저장소에 있는 할 일만 다시 예약한다.
  /// 저장소가 메모리라 껐다 켜면 할 일은 사라지는데 지난 실행의 알림은 OS에 남기 때문이다.
  Future<void> restoreReminders() async {
    try {
      final started = _ref.read(reminderEpochProvider).current;
      await _ref.read(notificationServiceProvider).cancelAllTodoReminders();
      await syncAllReminders(since: started);
    } catch (_) {
      // 알림은 덤이라 실패해도 앱 시작은 그대로 둔다.
    }
  }

  /// 지금 저장소의 할 일 알림을 모두 취소한다. 둘러보기↔로그인으로 저장소가 바뀌기 전이나
  /// 기록·계정을 지울 때 쓴다(바뀐 뒤에는 떠난 쪽 할 일을 찾을 수 없어 알림이 남는다).
  Future<void> cancelAllReminders() async {
    for (final todo in await _ref.read(todosRepositoryProvider).list()) {
      await _cancel(todo.id);
    }
  }

  /// 시각이 있고, 아직 안 했고, 시각이 앞으로이고, 알림 설정이 켜져 있고, 권한이 있으면 예약. 아니면 취소.
  /// 알림은 덤이라 실패해도 저장 흐름은 그대로 둔다.
  Future<void> _syncReminder(Todo todo, {int? since}) async {
    try {
      final epoch = _ref.read(reminderEpochProvider);
      final started = since ?? epoch.current;
      final service = _ref.read(notificationServiceProvider);
      final at = todo.remindAt;
      final now = _ref.read(clockProvider)();
      final settings = await _ref.read(settingsRepositoryProvider).get();
      final wanted =
          at != null &&
          !todo.done &&
          at.isAfter(now) &&
          settings.notifications.todoReminder &&
          await service.hasPermission();
      if (epoch.isStale(started)) return;
      if (wanted) {
        await service.scheduleTodoReminder(
          todoId: todo.id,
          title: todo.title,
          at: at,
        );
      } else {
        await service.cancelTodoReminder(todo.id);
      }
    } catch (_) {}
  }

  Future<void> _cancel(String id) async {
    try {
      await _ref.read(notificationServiceProvider).cancelTodoReminder(id);
    } catch (_) {}
  }
}

final todoActionsProvider = Provider<TodoActions>(TodoActions.new);

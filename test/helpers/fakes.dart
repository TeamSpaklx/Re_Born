import 'dart:async';

import 'package:reborn_app/core/platform/notification_service.dart';

/// 알림 서비스 가짜: OS 권한 허용 여부를 정해 두고, 예약·취소 호출을 기록한다.
class FakeNotificationService implements NotificationService {
  FakeNotificationService({this.allowed = true});

  bool allowed;
  int permissionRequests = 0;
  final scheduled = <(int, int)>[];
  int cancels = 0;
  final testNotifications = <Duration>[];
  final aiCommentNotifications = <({String entryId, Duration delay})>[];
  final openedController = StreamController<String>.broadcast();

  /// 예약된 체크리스트 알림: 할 일 id → (제목, 시각).
  final todoReminders = <String, ({String title, DateTime at})>{};
  String? launchId;

  @override
  Future<bool> hasPermission() async => allowed && permissionRequests > 0;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed;
  }

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async => scheduled.add((hour, minute));

  @override
  Future<void> cancelReminder() async => cancels++;

  @override
  Future<void> showTestNotification({Duration delay = Duration.zero}) async =>
      testNotifications.add(delay);

  @override
  Future<void> showAiCommentNotification({
    required String entryId,
    Duration delay = Duration.zero,
  }) async => aiCommentNotifications.add((entryId: entryId, delay: delay));

  @override
  Future<void> scheduleTodoReminder({
    required String todoId,
    required String title,
    required DateTime at,
  }) async => todoReminders[todoId] = (title: title, at: at);

  @override
  Future<void> cancelTodoReminder(String todoId) async =>
      todoReminders.remove(todoId);

  /// 할 일 알림을 모두 지운 횟수.
  int cancelAllTodoCalls = 0;

  @override
  Future<void> cancelAllTodoReminders() async {
    cancelAllTodoCalls++;
    todoReminders.clear();
  }

  @override
  Stream<String> get openedEntryIds => openedController.stream;

  @override
  Future<String?> launchEntryId() async => launchId;
}

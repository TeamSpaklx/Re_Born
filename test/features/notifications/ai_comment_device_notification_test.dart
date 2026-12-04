import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/core/platform/app_foreground.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/ai_comment/data/ai_comment_service.dart';
import 'package:reborn_app/features/ai_comment/data/fake_ai_comment_service.dart';
import 'package:reborn_app/features/ai_comment/models/ai_feedback.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';
import 'package:reborn_app/features/entries/presentation/entries_providers.dart';

import '../../helpers/fakes.dart';

final _now = DateTime(2026, 12, 5, 12);

class _FailingAi implements AiCommentService {
  @override
  Future<AiFeedback> analyze(Entry entry, {required CommentTone tone}) =>
      Future.error(Exception('AI 실패'));
}

/// AI 코멘트 도착 기기 알림 (SPEC F-10): 앱을 보고 있지 않을 때만 보낸다.
void main() {
  late FakeNotificationService notifications;

  Future<ProviderContainer> containerWith({
    bool foreground = false,
    bool permission = true,
    AiCommentService? ai,
  }) async {
    notifications = FakeNotificationService(allowed: permission);
    await notifications.requestPermission();
    final c = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => _now),
        notificationServiceProvider.overrideWithValue(notifications),
        aiCommentServiceProvider.overrideWithValue(
          ai ?? FakeAiCommentService(delay: Duration.zero, clock: () => _now),
        ),
        appInForegroundProvider.overrideWithValue(() => foreground),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<String> saveAndWait(ProviderContainer c) async {
    final entry = await c
        .read(recordActionsProvider)
        .save(body: '오늘 하루', emotion: Emotion.joy, intensity: 3);
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    return entry.id;
  }

  test('앱이 뒤에 있으면 코멘트 도착 때 그 일기로 기기 알림을 보낸다', () async {
    final c = await containerWith();
    final id = await saveAndWait(c);
    expect(notifications.aiCommentNotifications, [
      (entryId: id, delay: Duration.zero),
    ]);
  });

  test('앱이 앞에 있으면 기기 알림을 보내지 않는다(토스트만)', () async {
    final c = await containerWith(foreground: true);
    await saveAndWait(c);
    expect(notifications.aiCommentNotifications, isEmpty);
  });

  test('AI 코멘트 알림을 끄면 뒤에 있어도 보내지 않는다', () async {
    final c = await containerWith();
    final repo = c.read(settingsRepositoryProvider);
    final s = await repo.get();
    await repo.save(
      s.copyWith(notifications: s.notifications.copyWith(aiComment: false)),
    );
    await saveAndWait(c);
    expect(notifications.aiCommentNotifications, isEmpty);
  });

  test('OS 권한이 없으면 보내지 않는다', () async {
    final c = await containerWith(permission: false);
    await saveAndWait(c);
    expect(notifications.aiCommentNotifications, isEmpty);
  });

  test('분석이 실패해 코멘트가 없으면 보내지 않는다', () async {
    final c = await containerWith(ai: _FailingAi());
    await saveAndWait(c);
    expect(notifications.aiCommentNotifications, isEmpty);
  });
}

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/ai_comment/models/ai_feedback.dart';
import 'package:reborn_app/features/auth/data/in_memory_auth_repository.dart';
import 'package:reborn_app/features/auth/models/auth_user.dart';
import 'package:reborn_app/features/auth/presentation/auth_providers.dart';
import 'package:reborn_app/features/settings/data/in_memory_settings_repository.dart';
import 'package:reborn_app/features/settings/data/settings_repository.dart';
import 'package:reborn_app/features/settings/data/supabase_settings_repository.dart';
import 'package:reborn_app/features/settings/models/app_settings.dart';
import 'package:reborn_app/features/settings/presentation/settings_providers.dart';
import 'package:reborn_app/features/todos/presentation/todos_providers.dart';

import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;

import '../../helpers/fakes.dart';

/// 로그아웃이 끝난 뒤 서버 요청만 실패하는 상황(기기 로그인 정보는 이미 지워짐).
class _OfflineSignOut extends InMemoryAuthRepository {
  @override
  Future<void> signOut() async {
    await super.signOut();
    throw const AuthFailure(AuthFailureType.network);
  }
}

class BrokenSettings implements SettingsRepository {
  @override
  Future<AppSettings> get() async => throw StateError('offline');

  @override
  Future<void> save(AppSettings settings) async => throw StateError('offline');
}

/// 설정을 느리게 돌려주거나 느리게 저장하는 저장소.
class SlowSettings implements SettingsRepository {
  AppSettings value = const AppSettings(
    nickname: 'n',
    notifications: NotificationPrefs(reminder: true),
  );
  Completer<void>? holdGet;
  Object? saveError;

  @override
  Future<AppSettings> get() async {
    final snapshot = value;
    await holdGet?.future;
    return snapshot;
  }

  @override
  Future<void> save(AppSettings settings) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (saveError case final e?) {
      saveError = null;
      throw e;
    }
    value = settings;
  }
}

void main() {
  final now = DateTime(2026, 12, 15, 9);
  late FakeNotificationService service;

  ProviderContainer container0([InMemoryAuthRepository? auth]) {
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        notificationServiceProvider.overrideWithValue(service),
        authRepositoryProvider.overrideWithValue(
          auth ?? InMemoryAuthRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() => service = FakeNotificationService()..permissionRequests = 1);

  Future<void> signIn(ProviderContainer c) => c
      .read(authActionsProvider)
      .signIn(
        InMemoryAuthRepository.demoEmail,
        InMemoryAuthRepository.demoPassword,
      );

  Future<String> addTimedTodo(ProviderContainer c) async {
    await c
        .read(todoActionsProvider)
        .add(
          title: '약 먹기',
          now: now,
          remindAt: now.add(const Duration(hours: 3)),
        );
    return service.todoReminders.keys.last;
  }

  test('로그아웃하면 할 일 알림과 기록 리마인드를 모두 취소한다', () async {
    final c = container0();
    await signIn(c);
    final id = await addTimedTodo(c);
    final cancels = service.cancels;

    await c.read(authActionsProvider).signOut();

    expect(service.todoReminders, isNot(contains(id)));
    expect(service.cancels, greaterThan(cancels));
  });

  test('다른 계정으로 로그인하면 앞 계정의 체크리스트가 보이지 않는다', () async {
    final c = container0(
      InMemoryAuthRepository(accounts: {'b@reborn.app': 'password123'}),
    );
    await signIn(c);
    await addTimedTodo(c);

    await c.read(authActionsProvider).signOut();
    await c.read(authActionsProvider).signIn('b@reborn.app', 'password123');

    final titles = [
      for (final t in await c.read(todosRepositoryProvider).list()) t.title,
    ];
    expect(titles, isNot(contains('약 먹기')));
  });

  test('로그아웃 요청이 실패해도 기기에서는 로그아웃된다', () async {
    final c = container0(_OfflineSignOut());
    await signIn(c);

    await c.read(authActionsProvider).signOut();

    expect(c.read(sessionProvider), isNull);
  });

  test('로그인하면 그 계정의 알림을 다시 맞춘다', () async {
    final c = container0();
    await signIn(c);
    final id = await addTimedTodo(c);
    await c.read(authActionsProvider).signOut();

    await signIn(c);
    await pumpEventQueue();

    expect(service.todoReminders, contains(id));
  });

  test('삭제에 실패하면 취소했던 알림을 다시 예약한다', () async {
    final c = container0();
    await signIn(c);
    final id = await addTimedTodo(c);

    await expectLater(
      c.read(authActionsProvider).deleteAccount('wrong-password'),
      throwsA(isA<AuthFailure>()),
    );

    expect(service.todoReminders, contains(id));
    expect(c.read(sessionProvider), isNotNull);
  });

  test('Supabase가 있으면 로그인 사용자 설정은 서버에서, 둘러보기는 메모리에서 읽는다', () async {
    final client = SupabaseClient(
      'http://localhost:1',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);
    final c = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(service),
        supabaseClientProvider.overrideWithValue(client),
      ],
    );
    addTearDown(c.dispose);

    expect(
      c.read(settingsRepositoryProvider),
      isA<SupabaseSettingsRepository>(),
    );
    await c.read(authActionsProvider).browseAsGuest();
    expect(
      c.read(settingsRepositoryProvider),
      isA<InMemorySettingsRepository>(),
    );
  });

  ProviderContainer slowContainer(SlowSettings settings) {
    final c = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        notificationServiceProvider.overrideWithValue(service),
        authRepositoryProvider.overrideWithValue(
          InMemoryAuthRepository(accounts: {'b@reborn.app': 'password123'}),
        ),
        settingsRepositoryProvider.overrideWithValue(settings),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('로그아웃 뒤에 끝난 알림 맞추기는 알림을 다시 걸지 않는다', () async {
    final settings = SlowSettings();
    final c = slowContainer(settings);
    await signIn(c);
    await addTimedTodo(c);
    await c.read(authActionsProvider).signOut();
    final scheduled = service.scheduled.length;

    // 설정을 읽는 요청이 늦게 끝나는 동안 로그아웃한다.
    settings.holdGet = Completer<void>();
    await signIn(c);
    await c.read(authActionsProvider).signOut();
    settings.holdGet!.complete();
    await pumpEventQueue();

    expect(service.scheduled, hasLength(scheduled));
    expect(service.todoReminders, isEmpty);
  });

  test('저장이 끝나기 전에 다른 설정을 바꿔도 둘 다 남는다', () async {
    final settings = SlowSettings();
    final c = slowContainer(settings);
    final actions = c.read(settingsActionsProvider);

    await Future.wait([
      actions.setAiComment(false),
      actions.setTodoReminder(false),
      actions.saveNickname('새 이름'),
    ]);

    expect(settings.value.notifications.aiComment, isFalse);
    expect(settings.value.notifications.todoReminder, isFalse);
    expect(settings.value.nickname, '새 이름');
  });

  test('저장이 한 번 실패해도 다음 저장은 된다', () async {
    final settings = SlowSettings()..saveError = StateError('offline');
    final c = slowContainer(settings);
    final actions = c.read(settingsActionsProvider);

    final failed = actions.saveNickname('a');
    final next = actions.saveCommentTone(CommentTone.plain);

    await expectLater(failed, throwsStateError);
    await next;
    expect(settings.value.commentTone, CommentTone.plain);
    expect(settings.value.nickname, 'n');
  });

  Future<void> switchToB(ProviderContainer c) async {
    await c.read(authActionsProvider).signOut();
    await c.read(authActionsProvider).signIn('b@reborn.app', 'password123');
  }

  test('저장을 기다리는 동안 계정이 바뀌면 앞 계정의 변경은 버린다', () async {
    final settings = SlowSettings();
    final c = slowContainer(settings);
    await signIn(c);
    await pumpEventQueue();
    final actions = c.read(settingsActionsProvider);

    settings.holdGet = Completer<void>();
    final saves = [
      actions.saveNickname('A의 이름'),
      actions.saveCommentTone(CommentTone.plain),
    ];
    await switchToB(c);
    settings.holdGet!.complete();
    await Future.wait(saves);

    expect(settings.value.nickname, 'n');
    expect(settings.value.commentTone, CommentTone.warm);
  });

  test('계정이 바뀐 뒤에는 앞 계정의 요인 이름 바꾸기가 기록을 고치지 않는다', () async {
    final settings = SlowSettings();
    final c = slowContainer(settings);
    await signIn(c);
    await pumpEventQueue();
    final used = (await c.read(entriesRepositoryProvider).list())
        .expand((e) => e.factors)
        .first;

    settings.holdGet = Completer<void>();
    final rename = c
        .read(settingsActionsProvider)
        .updateCustomFactor(used, label: 'A의 요인', emoji: '🙂');
    await switchToB(c);
    settings.holdGet!.complete();
    await rename;

    final factors = (await c.read(entriesRepositoryProvider).list()).expand(
      (e) => e.factors,
    );
    expect(factors, isNot(contains('A의 요인')));
  });

  test('가입 직후 설정 저장이 실패해도 가입은 성공이다', () async {
    final c = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(service),
        settingsRepositoryProvider.overrideWithValue(BrokenSettings()),
      ],
    );
    addTearDown(c.dispose);

    await c
        .read(authActionsProvider)
        .signUp(email: 'n@reborn.app', password: 'password1', nickname: 'n');

    expect(c.read(sessionProvider)?.email, 'n@reborn.app');
  });
}

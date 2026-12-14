import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/data_revision.dart';
import '../../../app/guest_mode.dart';
import '../../../core/errors/app_error_log.dart';
import '../../notifications/data/reminder_epoch.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../todos/presentation/todos_providers.dart';
import '../models/auth_user.dart';

/// 지금 로그인한 사용자. null이면 로그인 화면으로 보낸다.
class SessionNotifier extends Notifier<AuthUser?> {
  @override
  AuthUser? build() => ref.read(authRepositoryProvider).currentUser;

  void set(AuthUser? user) => state = user;
}

final sessionProvider = NotifierProvider<SessionNotifier, AuthUser?>(
  SessionNotifier.new,
);

/// 지금 기록·체크리스트의 주인(마지막으로 로그인한 계정의 이메일). 다른 계정으로 로그인할 때만 바뀐다.
/// 로그아웃에는 그대로라, 같은 계정으로 돌아오면 저장소가 유지된다.
class DataOwnerNotifier extends Notifier<String?> {
  @override
  String? build() => ref.read(authRepositoryProvider).currentUser?.email;

  void set(String email) => state = email;
}

final dataOwnerProvider = NotifierProvider<DataOwnerNotifier, String?>(
  DataOwnerNotifier.new,
);

/// 로그인·로그아웃·계정 삭제. 실패하면 [AuthFailure]가 그대로 나간다.
class AuthActions {
  AuthActions(this._ref);

  final Ref _ref;

  Future<void> signIn(String email, String password) async {
    final user = await _ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: password);
    await _setGuest(false);
    _ref.read(dataOwnerProvider.notifier).set(user.email);
    _ref.read(sessionProvider.notifier).set(user);
    // 로그인을 기다리게 하지 않는다.
    unawaited(_syncNotifications());
  }

  /// 이메일 가입. 가입하면 바로 로그인 상태가 되어 투데이로 간다.
  /// 가입 화면 문구("가입은 … 동의하는 것으로 간주")대로 필수 동의(개인정보·감정 분석)를 켜고
  /// 선택 동의(사용 분석)는 끈 채로 시작한다. 닉네임은 가입 화면에서 받은 값이다.
  Future<void> signUp({
    required String email,
    required String password,
    required String nickname,
  }) async {
    final user = await _ref
        .read(authRepositoryProvider)
        .signUp(email: email, password: password, nickname: nickname.trim());
    await _setGuest(false);
    // 계정은 이미 만들어졌다. 닉네임 저장이 실패해도 가입 실패로 보이면 안 된다.
    await _bestEffort('signup-nickname', () async {
      final settings = _ref.read(settingsRepositoryProvider);
      final current = await settings.get();
      await settings.save(current.copyWith(nickname: nickname.trim()));
    });
    _ref.read(dataOwnerProvider.notifier).set(user.email);
    _ref.read(dataRevisionProvider.notifier).bump();
    _ref.read(sessionProvider.notifier).set(user);
  }

  /// 로그인 없이 둘러보기: 빈 기록으로 앱에 들어간다. 로그인 상태는 남기지 않는다.
  Future<void> browseAsGuest() async {
    await _setGuest(true);
    _ref.read(dataRevisionProvider.notifier).bump();
  }

  Future<void> signOut() async {
    // 로그아웃한 기기에 할 일 제목이 알림으로 뜨지 않게, 목록을 읽을 수 있을 때 먼저 취소한다.
    await _cancelNotifications();
    await _setGuest(false);
    final auth = _ref.read(authRepositoryProvider);
    // 서버 요청이 실패해도 기기의 로그인 정보가 지워졌으면 로그아웃이다.
    try {
      await auth.signOut();
    } on AuthFailure {
      if (auth.currentUser != null) rethrow;
    }
    _ref.read(sessionProvider.notifier).set(null);
  }

  /// 비밀번호로 다시 확인한 뒤 계정과 모든 데이터를 지운다(F-11).
  Future<void> deleteAccount(String password) async {
    // 계정이 지워지면 할 일 목록을 읽을 수 없으므로 알림부터 취소한다.
    await _cancelNotifications();
    try {
      await _ref.read(authRepositoryProvider).deleteAccount(password: password);
    } catch (_) {
      await _syncNotifications();
      rethrow;
    }
    // 서버 데이터는 계정과 함께 지워진다. 기기에만 있는 저장소를 비우며, 실패해도 삭제는 끝났다.
    await _bestEffort('delete-account-local', () async {
      await _ref.read(entriesRepositoryProvider).deleteAll();
      await _ref.read(todosRepositoryProvider).deleteAll();
    });
    _ref.read(sessionProvider.notifier).set(null);
    _ref.read(dataRevisionProvider.notifier).bump();
  }

  Future<void> _cancelNotifications() async {
    // 아직 돌고 있는 알림 맞추기가 취소한 알림을 다시 걸지 않게 먼저 끝낸다.
    _ref.read(reminderEpochProvider).expire();
    await _bestEffort('cancel-reminders', () async {
      await _ref.read(todoActionsProvider).cancelAllReminders();
    });
    await _bestEffort('cancel-daily-reminder', () async {
      await _ref.read(notificationServiceProvider).cancelReminder();
    });
  }

  /// 지금 계정의 설정·할 일대로 기기 알림을 다시 맞춘다.
  Future<void> _syncNotifications() async {
    final started = _ref.read(reminderEpochProvider).current;
    await _bestEffort('sync-daily-reminder', () async {
      await _ref.read(settingsActionsProvider).syncReminder(since: started);
    });
    await _bestEffort('sync-todo-reminders', () async {
      await _ref.read(todoActionsProvider).syncAllReminders(since: started);
    });
  }

  /// 덤으로 하는 일은 실패해도 계정 동작을 멈추지 않는다. 오류는 기록에 남긴다.
  Future<void> _bestEffort(String where, Future<void> Function() run) async {
    try {
      await run();
    } catch (error, stack) {
      if (!_ref.mounted) return;
      _ref.read(appErrorLogProvider).record(error, stack, where: where);
    }
  }

  /// 둘러보기 여부를 바꾼다. 바뀌면 기록·체크리스트 저장소가 통째로 갈리므로, 그 전에 떠나는 쪽
  /// 할 일의 기기 알림을 취소한다(갈린 뒤에는 그 할 일을 찾을 수 없어 알림이 남는다).
  Future<void> _setGuest(bool guest) async {
    if (_ref.read(guestModeProvider) == guest) return;
    await _ref.read(todoActionsProvider).cancelAllReminders();
    _ref.read(guestModeProvider.notifier).set(guest);
  }
}

final authActionsProvider = Provider<AuthActions>(AuthActions.new);

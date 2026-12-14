import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/data_revision.dart';
import '../../../core/platform/android_theme_mode.dart';
import '../../security/presentation/app_lock_controller.dart';
import '../data/theme_mode_store.dart';
import '../../ai_comment/models/ai_feedback.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../entries/models/factor.dart';
import '../../notifications/data/reminder_epoch.dart';
import '../../todos/presentation/todos_providers.dart';
import '../models/app_settings.dart';

/// 화면 모드: 기기 설정 따르기([ThemeMode.system]) / 라이트 / 다크.
/// 기기 설정을 따르면 iOS·Android의 라이트·다크 전환에 맞춰 앱도 바로 바뀐다(`MaterialApp.themeMode`).
/// 초기값은 저장소에서 동기로 읽어, 첫 프레임부터 저장된 모드로 그린다.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(themeModeStoreProvider).mode;

  /// 바로 화면에 반영하고, 저장은 뒤따른다(저장이 실패해도 이번 실행에서는 그대로 보인다).
  Future<void> setMode(ThemeMode value) async {
    state = value;
    try {
      await ref.read(themeModeStoreProvider).setMode(value);
    } catch (_) {}
    await AndroidThemeMode.apply(value);
  }
}

/// 설정 화면에 보이는 화면 모드 이름.
extension ThemeModeLabel on ThemeMode {
  String get label => switch (this) {
    ThemeMode.system => '기기 설정',
    ThemeMode.light => '라이트',
    ThemeMode.dark => '다크',
  };
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// 닉네임·알림·AI 코멘트 말투 설정.
final settingsProvider = FutureProvider<AppSettings>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(settingsRepositoryProvider).get();
});

/// 설정 변경과 데이터 삭제 (SPEC F-11).
class SettingsActions {
  SettingsActions(this._ref);

  final Ref _ref;

  /// 지금 줄 서 있는 마지막 저장. 다음 저장은 이것이 끝난 뒤에 읽는다.
  Future<void>? _lastSave;

  /// 지금 로그인한 계정. 저장을 기다리는 사이 바뀌면 그 변경은 버린다.
  String? get _account => _ref.read(sessionProvider)?.email;

  /// 저장은 설정 전체를 덮어쓰므로, 한 번에 하나씩 "최신 값 읽기 → [change] → 저장"을 한다.
  /// [change]는 자기가 바꾸는 값만 바꿔야 한다. 받은 값을 그대로 돌려주면 저장하지 않는다.
  Future<void> _update(AppSettings Function(AppSettings current) change) {
    // 누구의 설정을 바꾸는지는 줄을 서는 순간에 정한다.
    final account = _account;
    final previous = _lastSave;
    final save = () async {
      if (previous != null) await previous;
      if (_account != account) return;
      final repo = _ref.read(settingsRepositoryProvider);
      final current = await repo.get();
      if (_account != account) return;
      final next = change(current);
      if (identical(next, current)) return;
      await repo.save(next);
      _ref.read(dataRevisionProvider.notifier).bump();
    }();
    // 앞 저장이 실패해도 다음 저장은 한다. 오류는 그 저장을 부른 쪽이 받는다.
    _lastSave = save.catchError((Object _) {});
    return save;
  }

  Future<void> _updateNotifications(
    NotificationPrefs Function(NotificationPrefs prefs) change,
  ) => _update((s) => s.copyWith(notifications: change(s.notifications)));

  Future<NotificationPrefs> _notifications() async =>
      (await _ref.read(settingsRepositoryProvider).get()).notifications;

  Future<void> saveCommentTone(CommentTone tone) =>
      _update((s) => s.copyWith(commentTone: tone));

  /// 직접 만든 영향 요인을 더한다(같은 이름이면 그대로). [emoji]는 칩 앞 아이콘.
  Future<void> addCustomFactor(
    String label, {
    String emoji = Factor.customEmoji,
  }) {
    final name = label.trim();
    return _update(
      (s) => s.customFactors.any((f) => f.label == name)
          ? s
          : s.copyWith(
              customFactors: [
                ...s.customFactors,
                Factor.custom(name, emoji: emoji),
              ],
            ),
    );
  }

  /// 직접 만든 요인의 이름·아이콘을 바꾼다(목록 순서는 그대로).
  /// 이름이 바뀌면 그 요인을 고른 일기의 요인 이름도 새 이름으로 바꿔, 기록 카드·통계가 끊기지 않게 한다.
  Future<void> updateCustomFactor(
    String oldLabel, {
    required String label,
    required String emoji,
  }) async {
    final name = label.trim();
    final account = _account;
    await _update(
      (s) => s.copyWith(
        customFactors: [
          for (final f in s.customFactors)
            if (f.label == oldLabel) Factor.custom(name, emoji: emoji) else f,
        ],
      ),
    );
    if (name != oldLabel && _account == account) {
      final entries = _ref.read(entriesRepositoryProvider);
      for (final entry in await entries.list()) {
        if (_account != account) return;
        if (!entry.factors.contains(oldLabel)) continue;
        await entries.update(
          entry.copyWith(
            factors: [for (final l in entry.factors) l == oldLabel ? name : l],
          ),
        );
      }
      _ref.read(dataRevisionProvider.notifier).bump();
    }
  }

  /// 직접 만든 영향 요인을 지운다. 이미 쓴 일기의 요인 글자는 남는다.
  Future<void> removeCustomFactor(String label) => _update(
    (s) => s.copyWith(
      customFactors: [
        for (final f in s.customFactors)
          if (f.label != label) f,
      ],
    ),
  );

  Future<void> saveNickname(String nickname) =>
      _update((s) => s.copyWith(nickname: nickname.trim()));

  /// 프로필 사진을 바꾼다. [path]가 null이면 기본 캐릭터로 되돌린다.
  Future<void> saveProfileImage(String? path) => _update(
    (s) => path == null
        ? s.copyWith(clearProfileImage: true)
        : s.copyWith(profileImagePath: path),
  );

  Future<void> saveNotifications(NotificationPrefs prefs) =>
      _updateNotifications((_) => prefs);

  static (int, int) _parse(String hhmm) {
    final parts = hhmm.split(':');
    return (int.parse(parts[0]), int.parse(parts[1]));
  }

  /// 저장된 설정대로 OS 리마인드 예약을 맞춘다. 켜져 있으면 예약, 아니면 취소.
  /// 읽는 사이에 로그아웃 등으로 [since] 세대가 지나면 아무것도 하지 않는다.
  Future<void> syncReminder({int? since}) async {
    final epoch = _ref.read(reminderEpochProvider);
    final started = since ?? epoch.current;
    final prefs = await _notifications();
    if (epoch.isStale(started)) return;
    final service = _ref.read(notificationServiceProvider);
    if (prefs.reminder) {
      final (h, m) = _parse(prefs.reminderTime);
      await service.scheduleDailyReminder(hour: h, minute: m);
    } else {
      await service.cancelReminder();
    }
  }

  /// AI 코멘트 알림을 켜거나 끈다. 켤 때 OS 권한이 없으면 요청하고 그 결과를 돌려준다(끌 때는 true).
  /// 거부돼도 설정은 켜 둔다: 앱 안 알림 목록과 토스트는 권한과 상관없이 쓴다(SPEC F-10).
  Future<bool> setAiComment(bool on) async {
    await _updateNotifications((p) => p.copyWith(aiComment: on));
    if (!on) return true;
    final service = _ref.read(notificationServiceProvider);
    return await service.hasPermission() ||
        await _ref
            .read(appLockControllerProvider.notifier)
            .suspendWhile(service.requestPermission);
  }

  /// 체크리스트 시간 알림을 켜거나 끈다. 켤 때 OS 권한이 없으면 묻고, 남은 할 일의 예약을 다시 맞춘다.
  /// 권한이 거부돼도 설정은 켜 둔다(시각은 목록에 계속 보인다). 권한이 있으면 true.
  Future<bool> setTodoReminder(bool on) async {
    await _updateNotifications((p) => p.copyWith(todoReminder: on));
    final allowed = on
        ? await _ref.read(todoActionsProvider).ensureReminderPermission()
        : true;
    await _ref.read(todoActionsProvider).syncAllReminders();
    return allowed;
  }

  /// 기록 리마인드를 켜거나 끈다. 켤 때 OS 알림 권한이 없으면 요청하고, 거부되면 켜지 않고 false를 돌려준다.
  Future<bool> setReminder(bool on) async {
    final account = _account;
    final service = _ref.read(notificationServiceProvider);
    if (on) {
      final allowed =
          await service.hasPermission() ||
          await _ref
              .read(appLockControllerProvider.notifier)
              .suspendWhile(service.requestPermission);
      if (!allowed) return false;
    }
    if (_account != account) return true;
    await _updateNotifications((p) => p.copyWith(reminder: on));
    await syncReminder();
    return true;
  }

  /// 리마인드 시각을 바꾸고, 켜져 있으면 다시 예약한다.
  Future<void> setReminderTime(String hhmm) async {
    await _updateNotifications((p) => p.copyWith(reminderTime: hhmm));
    if ((await _notifications()).reminder) await syncReminder();
  }

  /// 가입 마지막 "알림 켜기": OS 권한을 요청하고, 허용되면 AI 코멘트 알림과 리마인드를 켠다.
  /// 거부되면 AI 코멘트 알림(앱 안 목록)만 켜고 false를 돌려준다.
  Future<bool> enableNotifications() async {
    final account = _account;
    final allowed = await _ref
        .read(appLockControllerProvider.notifier)
        .suspendWhile(_ref.read(notificationServiceProvider).requestPermission);
    if (_account != account) return allowed;
    await _updateNotifications((p) => p.copyWith(aiComment: true));
    if (allowed) return setReminder(true);
    return false;
  }

  /// 기록 전체 삭제: 일기와 거기 붙은 AI 코멘트, 체크리스트를 모두 지운다.
  /// 체크리스트도 기록 탭 안에 있고, AI 제안에서 담은 할 일은 일기 내용으로 만든 것이라 함께 지운다
  /// (계정 삭제와 같은 범위, 프로필·설정은 남는다).
  Future<void> deleteAllRecords() async {
    await _ref.read(todoActionsProvider).cancelAllReminders();
    await _ref.read(entriesRepositoryProvider).deleteAll();
    await _ref.read(todosRepositoryProvider).deleteAll();
    _ref.read(dataRevisionProvider.notifier).bump();
  }
}

final settingsActionsProvider = Provider<SettingsActions>(SettingsActions.new);

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../shared/widgets/app_time_picker_sheet.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/settings_group.dart';
import '../../security/presentation/app_lock_controller.dart';
import '../../settings/models/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';

/// 알림 설정: AI 코멘트 알림, 기록 리마인드와 시각, 체크리스트 시간 알림. AI 코멘트는 앱 안 목록·토스트에 더해,
/// 앱을 보고 있지 않을 때 기기 알림으로도 알린다. 앱이 꺼져 있을 때 오는 서버 푸시는 준비 중이다.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  /// "21:30" → "오후 9시 30분", "07:00" → "오전 7시".
  static String labelOf(String hhmm) {
    final parts = hhmm.split(':');
    final hour = int.parse(parts[0]);
    final minute = parts.length > 1 ? int.parse(parts[1]) : 0;
    final period = hour < 12 ? '오전' : '오후';
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return minute == 0 ? '$period $h시' : '$period $h시 $minute분';
  }

  static TimeOfDay _parse(String hhmm) {
    final parts = hhmm.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  static String _format(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime(
    BuildContext context,
    WidgetRef ref,
    NotificationPrefs prefs,
  ) async {
    final picked = await showAppTimePickerSheet(
      context,
      title: '언제 알려 드릴까요?',
      initial: _parse(prefs.reminderTime),
    );
    if (picked == null) return;
    final hhmm = _format(picked);
    if (hhmm == prefs.reminderTime) return;
    await ref.read(settingsActionsProvider).setReminderTime(hhmm);
  }

  /// 디버그 전용: 알림음·배너를 바로 확인한다. 권한이 없으면 먼저 요청한다.
  Future<void> _sendTest(
    BuildContext context,
    WidgetRef ref, {
    Duration delay = Duration.zero,
  }) async {
    final service = ref.read(notificationServiceProvider);
    final allowed = await ref
        .read(appLockControllerProvider.notifier)
        .suspendWhile(service.requestPermission);
    if (!allowed) {
      if (context.mounted) {
        showAppToast(context, '알림 권한이 꺼져 있어요. 기기 설정에서 켜 주세요.');
      }
      return;
    }
    await service.showTestNotification(delay: delay);
    if (context.mounted && delay > Duration.zero) {
      showAppToast(context, '${delay.inSeconds}초 뒤에 알림이 와요. 홈 화면으로 나가 보세요.');
    }
  }

  /// 디버그 전용: 코멘트가 달린 가장 최근 일기로 10초 뒤 AI 코멘트 기기 알림을 예약한다.
  /// 그 사이 홈 화면으로 나가면 배너를 보고, 누르면 그 일기 상세가 열리는지 확인한다.
  Future<void> _sendAiCommentTest(BuildContext context, WidgetRef ref) async {
    final entries = await ref.read(entriesRepositoryProvider).list();
    final withFeedback = [
      for (final e in entries)
        if (e.feedback != null) e,
    ]..sort((a, b) => b.feedback!.createdAt.compareTo(a.feedback!.createdAt));
    if (withFeedback.isEmpty) {
      if (context.mounted) showAppToast(context, '코멘트가 달린 기록이 없어요.');
      return;
    }
    final service = ref.read(notificationServiceProvider);
    final allowed = await ref
        .read(appLockControllerProvider.notifier)
        .suspendWhile(service.requestPermission);
    if (!allowed) {
      if (context.mounted) {
        showAppToast(context, '알림 권한이 꺼져 있어요. 기기 설정에서 켜 주세요.');
      }
      return;
    }
    await service.showAiCommentNotification(
      entryId: withFeedback.first.id,
      delay: const Duration(seconds: 10),
    );
    if (context.mounted) showAppToast(context, '10초 안에 홈 화면으로 나가 보세요.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final settings =
        ref.watch(settingsProvider).value ?? const AppSettings(nickname: '');
    final prefs = settings.notifications;
    final actions = ref.read(settingsActionsProvider);

    return PageScaffold(
      title: '알림 설정',
      subtitle: '필요한 알림만 골라서 받아요.',
      largeTitle: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageMargin,
          AppSpacing.space8,
          AppSpacing.pageMargin,
          AppSpacing.space40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsGroup(
              children: [
                SettingsRow.toggle(
                  key: const Key('notify-ai-comment'),
                  title: 'AI 코멘트 알림',
                  value: prefs.aiComment,
                  onChanged: (v) async {
                    final ok = await actions.setAiComment(v);
                    if (!ok && context.mounted) {
                      showAppToast(context, '기기 알림 권한이 꺼져 있어 앱 안에서만 알려 드려요.');
                    }
                  },
                ),
                SettingsRow.toggle(
                  key: const Key('notify-reminder'),
                  title: '기록 리마인드',
                  value: prefs.reminder,
                  onChanged: (v) async {
                    final ok = await actions.setReminder(v);
                    if (!ok && context.mounted) {
                      showAppToast(context, '알림 권한이 꺼져 있어요. 기기 설정에서 켜 주세요.');
                    }
                  },
                ),
                if (prefs.reminder)
                  SettingsRow.link(
                    key: const Key('notify-time'),
                    title: '알림 시간',
                    trailingText: labelOf(prefs.reminderTime),
                    onTap: () => _pickTime(context, ref, prefs),
                  ),
                SettingsRow.toggle(
                  key: const Key('notify-todo'),
                  title: '체크리스트 시간 알림',
                  value: prefs.todoReminder,
                  onChanged: (v) async {
                    final ok = await actions.setTodoReminder(v);
                    if (!ok && context.mounted) {
                      showAppToast(context, '알림 권한이 꺼져 있어 시간만 표시돼요.');
                    }
                  },
                ),
              ],
            ),
            if (kDebugMode) ...[
              const SizedBox(height: AppSpacing.space16),
              SettingsGroup(
                children: [
                  SettingsRow.link(
                    key: const Key('notify-test-now'),
                    title: '테스트 알림 바로 보내기 (개발용)',
                    onTap: () => _sendTest(context, ref),
                  ),
                  SettingsRow.link(
                    key: const Key('notify-test-delayed'),
                    title: '10초 뒤 테스트 알림 (개발용)',
                    onTap: () => _sendTest(
                      context,
                      ref,
                      delay: const Duration(seconds: 10),
                    ),
                  ),
                  SettingsRow.link(
                    key: const Key('notify-test-ai-comment'),
                    title: '10초 뒤 AI 코멘트 알림 (개발용)',
                    onTap: () => _sendAiCommentTest(context, ref),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.space16),
            Text(
              'AI 코멘트는 앱을 보고 있지 않을 때 기기 알림으로도 알려 드려요. 앱이 꺼져 있을 때 오는 알림은 준비 중이에요.',
              style: AppTextStyles.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

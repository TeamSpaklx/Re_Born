import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_assets.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_radii.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/korean_date.dart';
import '../../../../shared/widgets/app_dialogs.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_time_picker_sheet.dart';
import '../../../../shared/widgets/pressable.dart';
import '../../../../shared/widgets/tinted_svg.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../models/todo.dart';
import '../todos_providers.dart';

/// 체크리스트 하단 '추가하기'를 누르면 화면이 살짝 어두워지고 키보드 바로 위에 알약 입력칸이 뜬다
/// (안에 시계·+ 버튼, 시각을 고르면 위에 칩). +나 키보드 완료로 추가하면 칸이 비워진 채 남아 이어서 적을 수 있고,
/// 빈 칸에서 완료를 누르거나, 바깥을 누르거나, 키보드를 내리면 닫힌다.
Future<void> showTodoComposer(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '닫기',
    barrierColor: context.colors.scrim.withValues(alpha: 0.2),
    transitionDuration: AppMotion.fast,
    pageBuilder: (context, _, _) => const _TodoComposer(),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.enter,
        reverseCurve: AppMotion.exit,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 체크리스트 알림이 켜져 있는데 권한이 없으면 묻고, 거부되면 시각만 보인다고 알린다.
Future<void> ensureTodoReminderPermission(
  BuildContext context,
  WidgetRef ref,
) async {
  final prefs = ref.read(settingsProvider).value?.notifications;
  if (prefs != null && !prefs.todoReminder) return;
  final ok = await ref.read(todoActionsProvider).ensureReminderPermission();
  if (!ok && context.mounted) {
    showAppToast(context, '알림 권한이 꺼져 있어 시간만 표시돼요.');
  }
}

class _TodoComposer extends ConsumerStatefulWidget {
  const _TodoComposer();

  @override
  ConsumerState<_TodoComposer> createState() => _TodoComposerState();
}

class _TodoComposerState extends ConsumerState<_TodoComposer> {
  final _title = TextEditingController();
  String? _error;

  /// 시계 버튼으로 고른 시각(선택). 추가하면 비운다.
  DateTime? _remindAt;

  /// 키보드가 한 번 올라온 뒤 다시 내려가면 닫는다.
  bool _keyboardShown = false;
  bool _closing = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  Future<void> _add() async {
    final error = TodoValidator.validateTitle(_title.text);
    setState(() => _error = error);
    if (error != null) return;
    final now = ref.read(clockProvider)();
    await ref
        .read(todoActionsProvider)
        .add(title: _title.text, now: now, remindAt: _remindAt);
    _title.clear();
    if (mounted) setState(() => _remindAt = null);
  }

  /// 시각 휠을 열어 할 일 시각을 고른다(기본은 다음 정각). 지난 시각이면 내일로 잡는다.
  Future<void> _pickTime() async {
    final picked = await askTodoTime(context, ref, _remindAt);
    if (picked == null || !mounted) return;
    setState(() => _remindAt = picked);
    await ensureTodoReminderPermission(context, ref);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (keyboard > 0) {
      _keyboardShown = true;
    } else if (_keyboardShown && !_closing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
    final today = ref.watch(clockProvider)();
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 입력칸(TextField)은 Material 조상이 필요하다. 바탕은 투명이라 보이는 것은 없다(시트와 같은 방식).
    return Material(
      type: MaterialType.transparency,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pageMargin,
            0,
            AppSpacing.pageMargin,
            (keyboard > 0 ? keyboard : safeBottom) + AppSpacing.space8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_remindAt != null) ...[
                _TimeChip(
                  key: const Key('todo-time-chip'),
                  label: todoTimeLabel(_remindAt!, today),
                  onTap: _pickTime,
                  onClear: () => setState(() => _remindAt = null),
                ),
                const SizedBox(height: AppSpacing.space8),
              ],
              DecoratedBox(
                decoration: const BoxDecoration(
                  borderRadius: AppRadii.pillBorderRadius,
                  boxShadow: AppShadows.floating,
                ),
                child: AppTextField(
                  fieldKey: const Key('todo-title'),
                  controller: _title,
                  pill: true,
                  autofocus: true,
                  hint: '할 일을 적어 보세요.',
                  errorText: _error,
                  textInputAction: TextInputAction.done,
                  // 빈 칸에서 키보드 완료는 입력칸을 닫는다(+ 버튼은 빈 제목이면 안내).
                  onSubmitted: (text) {
                    if (text.trim().isEmpty) {
                      _close();
                      return;
                    }
                    _add();
                  },
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  suffix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _FieldIconButton(
                        key: const Key('todo-time'),
                        asset: AppAssets.phClockBold,
                        label: '시간 정하기',
                        color: _remindAt == null
                            ? colors.iconMuted
                            : colors.cta,
                        onTap: _pickTime,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(
                          right: AppSpacing.space8,
                        ),
                        child: _AddButton(
                          key: const Key('todo-add'),
                          onTap: _add,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "오늘 오후 1시" / "내일 오전 9시" / "10월 24일 오후 1시": 입력칸 아래 칩·고치기 시트의 시각 글자.
String todoTimeLabel(DateTime at, DateTime now) {
  final diff = daysBetween(dateOnly(now), dateOnly(at));
  final day = switch (diff) {
    0 => '오늘',
    1 => '내일',
    _ => '${at.month}월 ${at.day}일',
  };
  return '$day ${formatKoreanHour(at)}';
}

/// 시각 휠 시트를 열고, 고르면 다음에 올 그 시각(오늘 또는 내일)을 돌려준다. 닫으면 null.
Future<DateTime?> askTodoTime(
  BuildContext context,
  WidgetRef ref,
  DateTime? current,
) async {
  final now = ref.read(clockProvider)();
  final base = current ?? DateTime(now.year, now.month, now.day, now.hour + 1);
  final picked = await showAppTimePickerSheet(
    context,
    title: '언제 할까요?',
    initial: TimeOfDay(hour: base.hour, minute: base.minute),
  );
  if (picked == null) return null;
  return Todo.nextAt(picked.hour, picked.minute, ref.read(clockProvider)());
}

/// 입력칸 안의 작은 아이콘 버튼(시계). 누르는 영역 44.
class _FieldIconButton extends StatelessWidget {
  const _FieldIconButton({
    super.key,
    required this.asset,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String asset;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: TintedSvg(asset, color: color, width: 20, height: 20),
          ),
        ),
      ),
    );
  }
}

/// 입력칸 안 오른쪽 끝의 핑크 원 + 버튼("추가").
class _AddButton extends StatelessWidget {
  const _AddButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: '추가',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: colors.cta, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: TintedSvg(
            AppAssets.phPlusBold,
            color: colors.onCta,
            width: 18,
            height: 18,
          ),
        ),
      ),
    );
  }
}

/// 고른 시각 칩: 시계 + "오늘 오후 1시" + ×(지우기). 글자를 누르면 다시 고른다.
class _TimeChip extends StatelessWidget {
  const _TimeChip({
    super.key,
    required this.label,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.only(left: AppSpacing.space12),
      decoration: BoxDecoration(
        color: colors.ctaSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(
            onTap: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TintedSvg(
                  AppAssets.phClockBold,
                  color: colors.onCtaSoft,
                  width: 14,
                  height: 14,
                ),
                const SizedBox(width: AppSpacing.space4),
                Text(
                  label,
                  style: AppTextStyles.chipLabel.copyWith(
                    color: colors.onCtaSoft,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: '시간 지우기',
            excludeSemantics: true,
            child: Pressable(
              key: const Key('todo-time-clear'),
              onTap: onClear,
              child: SizedBox(
                width: 36,
                height: 32,
                child: Center(
                  child: TintedSvg(
                    AppAssets.phXBold,
                    color: colors.onCtaSoft,
                    width: 12,
                    height: 12,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

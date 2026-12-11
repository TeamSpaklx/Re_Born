import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_assets.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_radii.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/errors/app_error_log.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/korean_date.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_dialogs.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/check_row.dart';
import '../../../../shared/widgets/cta_button.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/list_section_header.dart';
import '../../../../shared/widgets/pressable.dart';
import '../../../../shared/widgets/tinted_svg.dart';
import '../../../../shared/widgets/swipe_action_row.dart';
import '../../models/todo.dart';
import '../todos_providers.dart';
import 'todo_composer.dart';

/// 기록 탭의 체크리스트 (F-04): 큰 "x/y 완료"와 핑크 진행 막대, 입력칸 하나(안에 시계·+ 버튼),
/// 날짜별 묶음("내일"·"오늘"·"어제"·"11월 27일 금요일")과 "완료" 묶음. 할 일에 시각을 정하면
/// 그 날짜 묶음에서 시각 순으로 먼저 놓이고, 알림 설정이 켜져 있으면 그 시각에 기기 알림이 온다.
/// 체크하면 핑크 원이 차오르고(완료 시각 기록), 왼쪽으로 밀면 수정·삭제 버튼이 드러난다.
/// 수정은 제목 고치기 시트, 삭제는 확인 창을 거쳐 지운다(밀기만으로는 지워지지 않는다).
class ChecklistSection extends ConsumerStatefulWidget {
  const ChecklistSection({super.key});

  @override
  ConsumerState<ChecklistSection> createState() => _ChecklistSectionState();
}

class _ChecklistSectionState extends ConsumerState<ChecklistSection> {
  Future<void> _toggle(Todo todo) async {
    final now = ref.read(clockProvider)();
    try {
      await ref.read(todoActionsProvider).setDone(todo, !todo.done, now);
    } catch (error, stack) {
      ref.read(appErrorLogProvider).record(error, stack, where: 'toggle-todo');
      // 저장에 실패하면 화면은 바뀌지 않고(원래대로) 안내만 보여 준다.
      if (mounted) showAppToast(context, '저장하지 못했어요. 다시 시도해 주세요.');
    }
  }

  Future<void> _edit(Todo todo) async {
    final result = await showAppBottomSheet<_TodoEdit>(
      context,
      title: '할 일 고치기',
      builder: (_) => _TodoEditBody(initial: todo),
    );
    if (result == null) return;
    final actions = ref.read(todoActionsProvider);
    try {
      var current = todo;
      if (result.title.trim() != todo.title) {
        await actions.rename(current, result.title);
        current = current.copyWith(title: result.title.trim());
      }
      if (result.remindAt != todo.remindAt) {
        // 권한을 먼저 받아야 저장하면서 바로 예약된다(나중에 받으면 예약이 빠진다).
        if (result.remindAt != null) {
          await ensureTodoReminderPermission(context, ref);
        }
        await actions.setRemindAt(current, result.remindAt);
      }
    } catch (error, stack) {
      ref.read(appErrorLogProvider).record(error, stack, where: 'rename-todo');
      if (mounted) showAppToast(context, '저장하지 못했어요. 다시 시도해 주세요.');
    }
  }

  /// 날짜 묶음 제목: 내일 / 오늘 / 어제 / "11월 27일 금요일"(다른 해면 앞에 연도).
  String _dayTitle(DateTime day, DateTime today) {
    final diff = daysBetween(day, today);
    if (diff == 0) return '오늘';
    if (diff == 1) return '어제';
    if (diff == -1) return '내일';
    final label = formatKoreanDate(day);
    return day.year == today.year ? label : '${day.year}년 $label';
  }

  Future<void> _delete(Todo todo) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '할 일을 삭제할까요?',
      message: '‘${todo.title}’을(를) 체크리스트에서 지워요. 되돌릴 수 없어요.',
      confirmLabel: '삭제',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(todoActionsProvider).delete(todo.id);
    } catch (error, stack) {
      ref.read(appErrorLogProvider).record(error, stack, where: 'delete-todo');
      if (mounted) showAppToast(context, '삭제하지 못했어요. 다시 시도해 주세요.');
    }
  }

  Widget _tile(Todo todo) {
    final colors = context.colors;
    const radius = AppRadii.pillBorderRadius;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.space8),
      child: SwipeActionRow(
        key: Key('todo-${todo.id}'),
        borderRadius: radius,
        actions: [
          SwipeAction(
            key: Key('todo-edit-${todo.id}'),
            label: '수정',
            asset: AppAssets.phPencilSimpleBold,
            color: colors.swipeEdit,
            onTap: () => _edit(todo),
          ),
          SwipeAction(
            key: Key('todo-delete-${todo.id}'),
            label: '삭제',
            asset: AppAssets.phTrashBold,
            color: colors.swipeDelete,
            onTap: () => _delete(todo),
          ),
        ],
        child: Container(
          padding: const EdgeInsets.only(
            left: AppSpacing.space20,
            right: AppSpacing.space12,
          ),
          decoration: BoxDecoration(
            color: colors.cardWhite,
            borderRadius: radius,
          ),
          child: KeyedSubtree(
            key: Key('todo-check-${todo.id}'),
            child: CheckRow(
              title: todo.title,
              subtitle: todo.remindAt == null
                  ? null
                  : formatKoreanHour(todo.remindAt!),
              checked: todo.done,
              onChanged: (_) => _toggle(todo),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final todos = ref.watch(todosProvider).value ?? const <Todo>[];
    final open = todos.where((t) => !t.done).toList();
    // 해야 할 일은 날짜별로 묶는다(최근 날짜가 먼저). 같은 날 안에서는 시각 있는 것이 이른 순으로 먼저.
    final today = ref.watch(clockProvider)();
    final byDay = <DateTime, List<Todo>>{};
    for (final todo in open) {
      byDay.putIfAbsent(todo.day, () => []).add(todo);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    for (final day in days) {
      byDay[day] = Todo.sortByTime(byDay[day]!);
    }
    final doneList = todos.where((t) => t.done).toList();
    final rate = todos.isEmpty
        ? 0
        : (doneList.length * 100 / todos.length).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '체크리스트',
          style: AppTextStyles.sectionTitle.copyWith(color: colors.textBlack),
        ),
        const SizedBox(height: AppSpacing.space12),
        Container(
          key: const Key('checklist-progress'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.space24,
            vertical: AppSpacing.space16,
          ),
          decoration: BoxDecoration(
            color: colors.cardWhite,
            borderRadius: AppRadii.pillBorderRadius,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${doneList.length}/${todos.length} 완료',
                    key: const Key('checklist-count'),
                    style: AppTextStyles.sectionTitle.copyWith(
                      color: colors.textBlack,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$rate%',
                    key: const Key('checklist-rate'),
                    style: AppTextStyles.groupTitle.copyWith(color: colors.cta),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.space12),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  key: const Key('checklist-bar'),
                  height: 10,
                  child: Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: colors.chip)),
                      AnimatedFractionallySizedBox(
                        duration: AppMotion.normal,
                        curve: AppMotion.move,
                        alignment: Alignment.centerLeft,
                        heightFactor: 1,
                        widthFactor: rate / 100,
                        child: ColoredBox(
                          key: const Key('checklist-bar-fill'),
                          color: colors.cta,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space8),
        if (todos.isEmpty)
          const AppCard.white(
            padding: EdgeInsets.zero,
            child: EmptyState(
              message: '체크리스트가 비어 있어요',
              hint: '해 보고 싶은 일을 적거나, AI 코멘트의 제안을 담아 보세요.',
            ),
          )
        else ...[
          for (final day in days) ...[
            ListSectionHeader(
              key: Key('todo-day-${day.year}-${day.month}-${day.day}'),
              title: _dayTitle(day, today),
            ),
            for (final todo in byDay[day]!) _tile(todo),
          ],
          if (doneList.isNotEmpty) ...[
            ListSectionHeader(title: '완료 ${doneList.length}'),
            for (final todo in doneList) _tile(todo),
          ],
        ],
      ],
    );
  }
}

/// 고치기 시트가 돌려주는 값: 새 제목과 시각(없으면 null).
typedef _TodoEdit = ({String title, DateTime? remindAt});

/// 할 일을 고치는 시트 내용: 제목 입력칸 + 시각 줄 + "저장". 저장하면 새 제목·시각을 돌려준다.
class _TodoEditBody extends ConsumerStatefulWidget {
  const _TodoEditBody({required this.initial});

  final Todo initial;

  @override
  ConsumerState<_TodoEditBody> createState() => _TodoEditBodyState();
}

class _TodoEditBodyState extends ConsumerState<_TodoEditBody> {
  late final _controller = TextEditingController(text: widget.initial.title);
  late DateTime? _remindAt = widget.initial.remindAt;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = TodoValidator.validateTitle(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(
      context,
    ).pop<_TodoEdit>((title: _controller.text.trim(), remindAt: _remindAt));
  }

  Future<void> _pick() async {
    final picked = await askTodoTime(context, ref, _remindAt);
    if (picked != null && mounted) setState(() => _remindAt = picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          fieldKey: const Key('todo-edit-field'),
          controller: _controller,
          hint: '할 일을 적어 보세요.',
          errorText: _error,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: AppSpacing.space12),
        Row(
          children: [
            Expanded(
              child: Pressable(
                key: const Key('todo-edit-time'),
                onTap: _pick,
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      TintedSvg(
                        AppAssets.phClockBold,
                        color: _remindAt == null
                            ? colors.iconMuted
                            : colors.cta,
                        width: 20,
                        height: 20,
                      ),
                      const SizedBox(width: AppSpacing.space8),
                      Text(
                        _remindAt == null
                            ? '시간 정하기'
                            : todoTimeLabel(_remindAt!, now),
                        style: AppTextStyles.body.copyWith(
                          color: _remindAt == null
                              ? colors.textSecondary
                              : colors.textBlack,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_remindAt != null)
              Semantics(
                button: true,
                label: '시간 지우기',
                excludeSemantics: true,
                child: Pressable(
                  key: const Key('todo-edit-time-clear'),
                  onTap: () => setState(() => _remindAt = null),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: TintedSvg(
                        AppAssets.phXBold,
                        color: colors.iconMuted,
                        width: 14,
                        height: 14,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.space16),
        CtaButton(
          key: const Key('todo-edit-save'),
          label: '저장',
          height: 52,
          onPressed: _submit,
        ),
      ],
    );
  }
}

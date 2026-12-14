import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/errors/app_error_log.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/utils/korean_date.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_dialogs.dart';
import '../../../../shared/widgets/check_row.dart';
import '../../models/todo.dart';
import '../todos_providers.dart';

/// 기록 탭 달력에서 고른 날([day])의 체크리스트: 제목 "체크리스트"와 "x/y 완료", 그날 할 일 행.
/// 할 일의 날짜는 시각이 있으면 그 날, 없으면 담은 날([Todo.day]). 할 일이 없으면 그리지 않는다.
/// 행을 누르면 체크리스트 칸과 똑같이 완료/해제된다.
class DayChecklistCard extends ConsumerWidget {
  const DayChecklistCard({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final all = ref.watch(todosProvider).value ?? const <Todo>[];
    final target = DateTime(day.year, day.month, day.day);
    final todos = [
      for (final t in all)
        if (t.day == target) t,
    ];
    if (todos.isEmpty) return const SizedBox.shrink();
    final open = Todo.sortByTime(todos.where((t) => !t.done));
    final done = todos.where((t) => t.done).toList();

    Future<void> toggle(Todo todo) async {
      try {
        await ref
            .read(todoActionsProvider)
            .setDone(todo, !todo.done, ref.read(clockProvider)());
      } catch (error, stack) {
        ref
            .read(appErrorLogProvider)
            .record(error, stack, where: 'toggle-day-todo');
        if (context.mounted) {
          showAppToast(context, '저장하지 못했어요. 다시 시도해 주세요.');
        }
      }
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.space8),
      child: AppCard.white(
        key: const Key('day-todos'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.space20,
          AppSpacing.space16,
          AppSpacing.space12,
          AppSpacing.space8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '체크리스트',
                    style: AppTextStyles.groupTitle.copyWith(
                      color: colors.textBlack,
                    ),
                  ),
                ),
                Text(
                  '${done.length}/${todos.length} 완료',
                  style: AppTextStyles.caption.copyWith(color: colors.cta),
                ),
              ],
            ),
            for (final todo in [...open, ...done])
              CheckRow(
                key: Key('day-todo-${todo.id}'),
                title: todo.title,
                subtitle: todo.remindAt == null
                    ? null
                    : formatKoreanHour(todo.remindAt!),
                checked: todo.done,
                onChanged: (_) => toggle(todo),
              ),
          ],
        ),
      ),
    );
  }
}

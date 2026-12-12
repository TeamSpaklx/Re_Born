import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/errors/app_error_log.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../../shared/widgets/app_text_button.dart';
import '../../../shared/widgets/cta_button.dart';
import '../../entries/models/entry.dart';
import '../../entries/presentation/entries_providers.dart';
import '../../todos/models/todo.dart';
import '../../todos/presentation/todos_providers.dart';
import 'ai_comment_pending.dart';

/// 일기 한 건의 AI 코멘트 카드: 받는 중 / 실패(다시 분석) / 코멘트 + 행동 제안(체크리스트에 담기).
/// 저장 직후 결과 화면과 기록 상세가 같이 쓴다.
/// 기다리는 동안은 [AiCommentPending](문구 + 스켈레톤), 보고 있는 중에 코멘트가 도착하면
/// 가볍게 진동하고 코멘트가 나타난 뒤 제안이 하나씩 이어서 올라온다('동작 줄이기'면 바로).
class AiFeedbackCard extends ConsumerStatefulWidget {
  const AiFeedbackCard({super.key, required this.entry});

  final Entry entry;

  @override
  ConsumerState<AiFeedbackCard> createState() => _AiFeedbackCardState();
}

class _AiFeedbackCardState extends ConsumerState<AiFeedbackCard>
    with SingleTickerProviderStateMixin {
  /// 도착 연출(코멘트 → 제안 차례로). 처음부터 코멘트가 있으면 끝난 상태로 시작한다.
  late final AnimationController _arrival = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: widget.entry.feedback == null ? 0 : 1,
  );

  Entry get entry => widget.entry;

  @override
  void didUpdateWidget(AiFeedbackCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final arrived =
        oldWidget.entry.feedback == null && widget.entry.feedback != null;
    if (arrived) {
      AppHaptics.tap();
      if (MediaQuery.disableAnimationsOf(context)) {
        _arrival.value = 1;
      } else {
        _arrival.forward(from: 0);
      }
    } else if (widget.entry.feedback == null) {
      _arrival.value = 0;
    }
  }

  @override
  void dispose() {
    _arrival.dispose();
    super.dispose();
  }

  /// [start]~[start]+0.45 구간에 살짝 올라오며 나타난다.
  Widget _rise(double start, Widget child) {
    final curve = CurvedAnimation(
      parent: _arrival,
      curve: Interval(
        start,
        (start + 0.45).clamp(0, 1),
        curve: AppMotion.enter,
      ),
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: curve.drive(
          Tween(begin: const Offset(0, 0.15), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  Future<void> _addTodo(String title) async {
    // 되돌리기는 카드가 사라진 뒤에 눌릴 수도 있어서 동작 객체를 먼저 잡아 둔다.
    final actions = ref.read(todoActionsProvider);
    try {
      final todo = await actions.add(
        title: title,
        source: TodoSource.suggestion,
        entryId: entry.id,
        now: ref.read(clockProvider)(),
      );
      if (context.mounted) {
        showAppToast(
          context,
          '체크리스트에 담았어요',
          success: true,
          actionLabel: '되돌리기',
          onAction: () => actions.delete(todo.id),
        );
      }
    } catch (error, stack) {
      ref.read(appErrorLogProvider).record(error, stack, where: 'add-todo');
      if (context.mounted) showAppToast(context, '담지 못했어요. 다시 시도해 주세요.');
    }
  }

  Future<void> _undoTodo(Todo todo) async {
    final actions = ref.read(todoActionsProvider);
    final errorLog = ref.read(appErrorLogProvider);
    try {
      await actions.delete(todo.id);
      if (mounted) showAppToast(context, '체크리스트에서 뺐어요');
    } catch (error, stack) {
      errorLog.record(error, stack, where: 'undo-suggestion-todo');
      if (mounted) showAppToast(context, '되돌리지 못했어요. 다시 시도해 주세요.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final feedback = entry.feedback;
    final todos = ref.watch(todosProvider).value ?? const <Todo>[];
    Todo? addedTodo(String title) => todos
        .where((t) => t.entryId == entry.id && t.title == title)
        .firstOrNull;

    final Widget body;
    if (feedback != null) {
      final suggestionStep = feedback.suggestions.length < 2
          ? 0.0
          : 0.3 / (feedback.suggestions.length - 1);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rise(
            0,
            Text(
              feedback.comment,
              key: const Key('ai-comment'),
              style: AppTextStyles.recordCardSubtitle.copyWith(
                color: colors.textBlack,
                height: 1.6,
              ),
            ),
          ),
          if (feedback.suggestions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.space20),
            Text(
              '이런 걸 해 보면 어떨까요?',
              style: AppTextStyles.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.space8),
            for (final (i, s) in feedback.suggestions.indexed)
              _rise(
                0.2 + i * suggestionStep,
                _SuggestionRow(
                  key: Key('ai-suggestion-$i'),
                  title: s,
                  added: addedTodo(s) != null,
                  onAdd: () => _addTodo(s),
                  onUndo: () {
                    final todo = addedTodo(s);
                    if (todo != null) _undoTodo(todo);
                  },
                ),
              ),
          ],
        ],
      );
    } else if (entry.analysisStatus == AnalysisStatus.failed) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'AI 코멘트를 받지 못했어요.',
            style: AppTextStyles.body.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.space12),
          CtaButton(
            label: '다시 분석',
            height: 48,
            onPressed: () =>
                ref.read(recordActionsProvider).retryAnalysis(entry.id),
          ),
        ],
      );
    } else {
      body = const AiCommentPending();
    }

    return AppCard.white(
      padding: const EdgeInsets.all(AppSpacing.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'AI 코멘트',
            style: AppTextStyles.groupTitle.copyWith(color: colors.textBlack),
          ),
          const SizedBox(height: AppSpacing.space12),
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.normal,
            curve: AppMotion.move,
            alignment: Alignment.topCenter,
            child: body,
          ),
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    super.key,
    required this.title,
    required this.added,
    required this.onAdd,
    required this.onUndo,
  });

  final String title;
  final bool added;
  final VoidCallback onAdd;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.space8),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.space16,
        AppSpacing.space12,
        AppSpacing.space12,
        AppSpacing.space12,
      ),
      decoration: BoxDecoration(
        color: colors.chip,
        borderRadius: BorderRadius.circular(AppRadii.button),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTextStyles.body.copyWith(color: colors.textStrong),
            ),
          ),
          const SizedBox(width: AppSpacing.space8),
          added
              ? AppTextButton(
                  label: '되돌리기',
                  color: colors.brand,
                  onTap: onUndo,
                )
              : AppTextButton(
                  label: '체크리스트에 담기',
                  color: colors.textStrong,
                  onTap: onAdd,
                ),
        ],
      ),
    );
  }
}

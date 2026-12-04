import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/bottom_nav_tokens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../app/theme/app_motion.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../core/errors/app_error_log.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../../shared/widgets/app_refresh_control.dart';
import '../../../shared/widgets/cta_button.dart';
import '../../todos/models/todo.dart';
import '../../todos/presentation/todos_providers.dart';
import '../models/action_suggestion.dart';
import '../models/home_summary.dart';
import 'home_providers.dart';
import 'widgets/action_suggestion_card.dart';
import 'widgets/home_error_view.dart';
import 'widgets/home_greeting.dart';
import 'widgets/home_skeleton.dart';
import 'widgets/home_top_bar.dart';
import 'widgets/record_card_after.dart';
import 'widgets/record_card_before.dart';
import 'widgets/section_title_row.dart';
import 'widgets/weekly_emotion_card.dart';

/// 홈 탭: 인사 · 기록 카드(전/후) · 이번 주 감정 흐름 · AI 행동 제안.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(homeSummaryProvider);
    final background = context.colors.background;

    /// 당겨서 새로고침: 홈 데이터를 다시 읽는다. 실패하면 지금 내용을 그대로 두고 토스트로 알린다.
    Future<void> refresh() async {
      ref.invalidate(homeSummaryProvider);
      try {
        await ref.read(homeSummaryProvider.future);
      } catch (error, stack) {
        ref
            .read(appErrorLogProvider)
            .record(error, stack, where: 'home-refresh');
        if (context.mounted) showAppToast(context, '새로고침하지 못했어요');
      }
    }

    return Scaffold(
      backgroundColor: background,
      body: summary.when(
        skipLoadingOnReload: true,
        // 값이 있는 상태에서 다시 불러오다 실패하면 오류 화면 대신 지금 내용을 유지한다.
        skipError: true,
        data: (data) => _HomeContent(summary: data, onRefresh: refresh),
        loading: () => const HomeSkeleton(),
        error: (error, stack) =>
            HomeErrorView(onRetry: () => ref.invalidate(homeSummaryProvider)),
      ),
    );
  }
}

class _HomeContent extends ConsumerStatefulWidget {
  const _HomeContent({required this.summary, required this.onRefresh});

  final HomeSummary summary;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends ConsumerState<_HomeContent> {
  final _scrollController = ScrollController();
  int _greetingRevision = 0;
  bool _suggestionsExpanded = false;

  /// 방금 담은 제안: 채워진 원을 잠깐 보여 준 뒤 목록에서 뺀다(자리 번호와 함께 보관).
  final _justAdded = <String, ({ActionSuggestion suggestion, int slot})>{};

  HomeSummary get summary => widget.summary;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 상단 바의 로고를 누르면 맨 위로 부드럽게 올라간다.
  void _scrollToTop() {
    if (!_scrollController.hasClients || _scrollController.offset <= 0) return;
    _scrollController.animateTo(
      0,
      duration: HomeLayout.scrollToTopDuration,
      curve: Curves.easeInOutCubic,
    );
  }

  /// 제안을 체크리스트에 담는다. 담으면 원이 채워지고 잠시 뒤 다음 제안이 그 자리로 온다.
  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    ActionSuggestion suggestion,
    int slot,
  ) async {
    if (suggestion.added || _justAdded.containsKey(suggestion.id)) return;
    setState(() {
      _justAdded[suggestion.id] = (
        suggestion: suggestion.asAdded(),
        slot: slot,
      );
    });
    Future<void>.delayed(HomeLayout.suggestionSwapDelay, () {
      if (mounted) setState(() => _justAdded.remove(suggestion.id));
    });
    final actions = ref.read(todoActionsProvider);
    final todo = await actions.add(
      title: suggestion.title,
      source: TodoSource.suggestion,
      entryId: suggestion.entryId,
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
  }

  /// 화면에 보일 제안: 새로 계산된 제안 앞에 방금 담은 카드를 제자리에 끼워 넣는다.
  List<ActionSuggestion> _visibleSuggestions() {
    final shown = [...summary.suggestions];
    final kept = _justAdded.values.toList()
      ..sort((a, b) => a.slot.compareTo(b.slot));
    for (final k in kept) {
      shown.insert(k.slot.clamp(0, shown.length), k.suggestion);
    }
    return shown;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const margin = EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin);
    final suggestions = _visibleSuggestions();

    Widget card(Widget child) => Padding(padding: margin, child: child);

    return Stack(
      children: [
        CustomScrollView(
          controller: _scrollController,
          // 당겨서 새로고침을 위해 iOS처럼 끝에서 튀는 스크롤(Android도 같음).
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // 상단 바(고정)가 차지하는 자리. 고정 헤더라서 새로고침 스피너가 바 아래에 나타나고,
            // 내용은 지금처럼 유리 바 뒤로 지나간다.
            SliverPersistentHeader(
              pinned: true,
              delegate: _TopBarSpace(HomeTopBar.heightOf(context)),
            ),
            AppRefreshControl(
              onRefresh: () {
                setState(() => _greetingRevision++);
                return widget.onRefresh();
              },
            ),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: HomeLayout.headerToDate),
                  HomeGreeting(
                    today: summary.today,
                    nickname: summary.nickname,
                    revision: _greetingRevision,
                  ),
                  const SizedBox(height: HomeLayout.greetingToRecordCard),
                  card(
                    summary.todayRecorded
                        ? RecordCardAfter(
                            streak: summary.streak,
                            comment: summary.todayComment,
                            commentPending: summary.todayCommentPending,
                            emotion: summary.todayEmotion,
                            intensity: summary.todayIntensity,
                            count: summary.todayCount,
                            onViewToday: () {
                              final id = summary.todayEntryId;
                              if (id != null) {
                                context.push(AppRoutes.recordDetail(id));
                              }
                            },
                          )
                        : RecordCardBefore(
                            streak: summary.streak.current,
                            // 기록 탭을 거치지 않고 작성 화면을 바로 연다.
                            onRecord: () => context.push(AppRoutes.recordNew),
                          ),
                  ),
                  const SizedBox(height: HomeLayout.recordCardToGraph),
                  card(
                    WeeklyEmotionCard(
                      flow: summary.weeklyEmotion,
                      onTitleTap: () => context.go(AppRoutes.analysis),
                    ),
                  ),
                  const SizedBox(height: HomeLayout.graphToActionTitle),
                  SectionTitleRow(
                    title: '오늘 해볼까요?',
                    trailingChevron: true,
                    onTitleTap: () => context.go(AppRoutes.checklist),
                  ),
                  const SizedBox(height: HomeLayout.sectionTitleToCard),
                  if (suggestions.isEmpty)
                    card(
                      summary.suggestionsDone
                          ? _SuggestionsDone(
                              onOpenChecklist: () =>
                                  context.go(AppRoutes.checklist),
                            )
                          : Text(
                              '일기를 쓰면 AI가 해 볼 만한 일을 제안해 드려요.',
                              style: AppTextStyles.body.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                    ),
                  for (final (i, s) in suggestions.take(4).indexed) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.actionCardGap),
                    card(
                      AnimatedSwitcher(
                        duration: AppMotion.normal,
                        switchInCurve: AppMotion.enter,
                        child: ActionSuggestionCard(
                          key: ValueKey(s.id),
                          suggestion: s,
                          onTap: () =>
                              context.push(AppRoutes.recordDetail(s.entryId)),
                          onAdd: () => _add(context, ref, s, i),
                        ),
                      ),
                    ),
                  ],
                  if (suggestions.length > 4) ...[
                    ClipRect(
                      child: AnimatedSize(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : AppMotion.normal,
                        curve: AppMotion.enter,
                        alignment: Alignment.topCenter,
                        child: _suggestionsExpanded
                            ? Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.actionCardGap,
                                ),
                                child: Column(
                                  children: [
                                    for (final (i, s)
                                        in suggestions.indexed.skip(4)) ...[
                                      if (i > 4)
                                        const SizedBox(
                                          height: AppSpacing.actionCardGap,
                                        ),
                                      card(
                                        ActionSuggestionCard(
                                          key: ValueKey(s.id),
                                          suggestion: s,
                                          onTap: () => context.push(
                                            AppRoutes.recordDetail(s.entryId),
                                          ),
                                          onAdd: () => _add(context, ref, s, i),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space16),
                    card(
                      CtaButton(
                        key: const Key('home-suggestions-toggle'),
                        label: _suggestionsExpanded
                            ? 'AI 코멘트 제안 접기'
                            : 'AI 코멘트 제안 펼치기',
                        height: 48,
                        variant: CtaVariant.secondary,
                        onPressed: () => setState(
                          () => _suggestionsExpanded = !_suggestionsExpanded,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: BottomNavTokens.scrollBottomPadding),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: HomeTopBar(onLogoTap: _scrollToTop),
        ),
      ],
    );
  }
}

/// 상단 바 높이만큼 비워 두는 투명한 고정 헤더(실제 바는 화면 위에 따로 그린다).
class _TopBarSpace extends SliverPersistentHeaderDelegate {
  const _TopBarSpace(this.height);

  final double height;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const SizedBox.expand();

  @override
  bool shouldRebuild(_TopBarSpace oldDelegate) => oldDelegate.height != height;
}

/// 제안을 모두 담았을 때의 한 줄 안내와 체크리스트로 가는 버튼.
class _SuggestionsDone extends StatelessWidget {
  const _SuggestionsDone({required this.onOpenChecklist});

  final VoidCallback onOpenChecklist;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard.white(
      padding: const EdgeInsets.all(AppSpacing.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '오늘 제안을 모두 담았어요',
            style: AppTextStyles.groupTitle.copyWith(color: colors.textBlack),
          ),
          const SizedBox(height: 4),
          Text(
            '체크리스트에서 하나씩 해 보세요.',
            style: AppTextStyles.body.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.space12),
          CtaButton(
            label: '체크리스트 보기',
            height: 44,
            variant: CtaVariant.soft,
            onPressed: onOpenChecklist,
          ),
        ],
      ),
    );
  }
}

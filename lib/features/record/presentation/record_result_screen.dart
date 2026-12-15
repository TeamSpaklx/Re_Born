import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/bottom_cta_bar.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/success_burst.dart';
import '../../ai_comment/presentation/ai_feedback_card.dart';
import '../../entries/models/intensity_level.dart';
import '../../entries/presentation/entries_providers.dart';
import '../../entries/presentation/widgets/diary_card.dart';
import '../../entries/presentation/widgets/emotion_face.dart';
import '../../entries/presentation/widgets/factor_pills.dart';
import 'widgets/entry_missing_view.dart';

/// 일기를 저장한 직후 화면: 고른 감정·강도 요약과 AI 코멘트(받는 중 → 도착), 행동 제안.
/// 제안은 바로 체크리스트에 담을 수 있다. "확인"을 누르면 원래 탭으로 돌아간다.
/// 열리면 제목 옆에서 체크 애니메이션([SuccessBurst])이 한 번 재생되고, 그 사이 아래 카드들이
/// 살짝 올라오며 나타난다('동작 줄이기'면 바로 보임). 이 화면은 새 기록 저장 직후에만 온다.
class RecordResultScreen extends ConsumerStatefulWidget {
  const RecordResultScreen({super.key, required this.entryId});

  final String entryId;

  @override
  ConsumerState<RecordResultScreen> createState() => _RecordResultScreenState();
}

class _RecordResultScreenState extends ConsumerState<RecordResultScreen>
    with SingleTickerProviderStateMixin {
  /// 카드가 나타나는 흐름(체크가 그려지는 동안 뒤따라 올라온다).
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reveal.status != AnimationStatus.dismissed) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _reveal.value = 1;
    } else {
      _reveal.forward();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  /// [start]~[start]+0.5 구간에 아래에서 16만큼 올라오며 나타난다.
  Widget _rise(double start, Widget child) {
    final curve = CurvedAnimation(
      parent: _reveal,
      curve: Interval(start, (start + 0.5).clamp(0, 1), curve: AppMotion.enter),
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: curve.drive(
          Tween(begin: const Offset(0, 0.08), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  void _close(BuildContext context) {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(AppRoutes.record);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final entryAsync = ref.watch(entryProvider(widget.entryId));
    final entry = entryAsync.value;
    if (entry == null) {
      return EntryMissingView(
        entry: entryAsync,
        onRetry: () => ref.invalidate(entryProvider(widget.entryId)),
      );
    }
    final level = IntensityLevel.of(entry.intensity);

    return PageScaffold(
      title: '오늘의 마음을\n기록했어요',
      largeTitle: true,
      // 제목 옆에서 체크가 한 번 그려진다.
      titleTrailing: const SuccessBurst(
        key: Key('record-success'),
        size: 80,
        semanticLabel: '오늘의 마음을 저장했어요',
      ),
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
            _rise(
              0.3,
              AppCard.white(
                padding: const EdgeInsets.all(AppSpacing.space16),
                child: Row(
                  children: [
                    EmotionFace(emotion: entry.emotion, size: 48),
                    const SizedBox(width: AppSpacing.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.emotion.label,
                            style: AppTextStyles.groupTitle.copyWith(
                              color: colors.textBlack,
                            ),
                          ),
                          if (level != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              '강도 ${level.value}단계 · ${level.label}',
                              key: const Key('result-level'),
                              style: AppTextStyles.body.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (entry.factors.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.space12),
              _rise(
                0.35,
                FactorPills(
                  key: const Key('result-factors'),
                  labels: entry.factors,
                ),
              ),
            ],
            if (entry.body.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.space16),
              _rise(
                0.4,
                DiaryCard(key: const Key('result-diary'), body: entry.body),
              ),
            ],
            const SizedBox(height: AppSpacing.space16),
            _rise(0.5, AiFeedbackCard(entry: entry)),
          ],
        ),
      ),
      bottom: BottomCtaBar(label: '확인', onPressed: () => _close(context)),
    );
  }
}

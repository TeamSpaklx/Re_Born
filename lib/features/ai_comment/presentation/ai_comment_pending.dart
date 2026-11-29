import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../shared/widgets/skeleton.dart';

/// AI 코멘트를 기다리는 동안: 위에 지금 하는 일 문구, 아래에 도착할 모양(코멘트 두 줄 + 제안 세 칸)의
/// 스켈레톤. 오래 걸리면 문구가 바뀌고, 15초가 넘으면 "닫아도 도착하면 알려 드릴게요"로 나가도 된다고 알린다.
/// 앱은 30초가 지나면 실패로 처리한다(`AnalysisService.feedbackTimeout`).
class AiCommentPending extends StatefulWidget {
  const AiCommentPending({super.key});

  /// (이 시간이 지나면, 보여 줄 문구).
  static const stages = [
    (Duration.zero, '일기를 읽고 있어요…'),
    (Duration(seconds: 5), '코멘트를 정리하고 있어요…'),
    (Duration(seconds: 15), '조금 오래 걸리네요. 닫아도 도착하면 알려 드릴게요.'),
  ];

  @override
  State<AiCommentPending> createState() => _AiCommentPendingState();
}

class _AiCommentPendingState extends State<AiCommentPending> {
  int _stage = 0;
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    // 일정 시간이 지날 때만 다시 그린다(1초마다 그리지 않는다).
    for (var i = 1; i < AiCommentPending.stages.length; i++) {
      _timers.add(
        Timer(AiCommentPending.stages[i].$1, () {
          if (mounted) setState(() => _stage = i);
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      key: const Key('ai-comment-pending'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CupertinoActivityIndicator(color: colors.brand, radius: 8),
            const SizedBox(width: AppSpacing.space12),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  AiCommentPending.stages[_stage].$2,
                  key: const Key('ai-comment-pending-message'),
                  style: AppTextStyles.body.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space16),
        // 도착할 모양: 코멘트 두 줄 + 제안 세 칸.
        ExcludeSemantics(
          child: SkeletonPulse(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBox(width: double.infinity, height: 14),
                const SizedBox(height: AppSpacing.space8),
                const FractionallySizedBox(
                  widthFactor: 0.6,
                  child: SkeletonBox(height: 14),
                ),
                const SizedBox(height: AppSpacing.space20),
                for (var i = 0; i < 3; i++) ...[
                  const SkeletonBox(
                    width: double.infinity,
                    height: 48,
                    radius: AppRadii.button,
                  ),
                  if (i < 2) const SizedBox(height: AppSpacing.space8),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

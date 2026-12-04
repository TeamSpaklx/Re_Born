import 'package:flutter/material.dart';

import '../../../app/theme/app_assets.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/tinted_svg.dart';
import '../../analysis/score_series_builder.dart';
import '../../analysis/stats_window.dart';
import '../../analysis/weekday_pattern_builder.dart';

/// 소수 한 자리(정수면 소수 없이), 양수는 +.
String signedScore(double v) {
  final text = v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(1);
  return v > 0 ? '+$text' : text;
}

/// 막대 하나가 가리키는 기간: "10월 21일 (수)", "11월 24일~30일", "2026년 11월".
String bucketLabel(ScoreBucket b, StatsBucketUnit unit) => switch (unit) {
  StatsBucketUnit.day =>
    '${b.start.month}월 ${b.start.day}일 '
        '(${WeekdayPattern.labels[b.start.weekday - 1]})',
  StatsBucketUnit.week =>
    '${b.start.month}월 ${b.start.day}일~'
        '${b.end.month == b.start.month ? '' : '${b.end.month}월 '}${b.end.day}일',
  StatsBucketUnit.month => '${b.start.year}년 ${b.start.month}월',
};

/// 분석 그래프 카드 머리글: 작은 제목(평균/막대 날짜), 큰 숫자, 기간·일기 수,
/// 오른쪽 이전·다음 기간 버튼. 애플 건강 앱 상세 화면 머리글을 해석(추정).
class AnalysisHeader extends StatelessWidget {
  const AnalysisHeader({
    super.key,
    required this.series,
    required this.selected,
    required this.onPrevious,
    required this.onNext,
  });

  final ScoreSeries series;

  /// 선택된 막대 번호(없으면 null).
  final int? selected;
  final VoidCallback onPrevious;

  /// 지금 기간이면 null(버튼 흐리게).
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final window = series.window;
    final bucket = selected == null ? null : series.buckets[selected!];
    final value = bucket == null ? series.average : bucket.average;
    final caption = AppTextStyles.caption.copyWith(color: colors.textSecondary);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bucket == null ? '평균' : bucketLabel(bucket, window.unit),
                style: caption.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    value == null ? '기록 없음' : signedScore(value),
                    key: const Key('analysis-value'),
                    style:
                        (value == null
                                ? AppTextStyles.sectionTitle
                                : AppTextStyles.statNumber)
                            .copyWith(color: colors.textBlack),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: 2),
                    Text(
                      '점',
                      style: AppTextStyles.statUnit.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                bucket == null
                    ? '${window.rangeLabel} · 일기 ${series.entryCount}개'
                    : '일기 ${bucket.count}개',
                key: const Key('emotion-score-summary'),
                style: caption,
              ),
            ],
          ),
        ),
        _NavButton(
          key: const Key('analysis-prev'),
          flip: true,
          label: '이전 기간',
          onTap: onPrevious,
        ),
        _NavButton(
          key: const Key('analysis-next'),
          flip: false,
          label: '다음 기간',
          onTap: onNext,
        ),
      ],
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    super.key,
    required this.flip,
    required this.label,
    required this.onTap,
  });

  final bool flip;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Opacity(
              opacity: enabled ? 1 : 0.3,
              child: Transform.flip(
                flipX: flip,
                child: TintedSvg(
                  AppAssets.ixArrowRight,
                  color: context.colors.iconStrong,
                  width: 20,
                  height: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 지난 기간 대비 추세 한 줄: "추세 · +0.8" 또는 "계산할 수 없음".
class AnalysisTrendRow extends StatelessWidget {
  const AnalysisTrendRow({super.key, required this.trend});

  final double? trend;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final t = trend;
    return Row(
      children: [
        Expanded(
          child: Text(
            '지난 기간 대비 추세',
            style: AppTextStyles.body.copyWith(color: colors.textStrong),
          ),
        ),
        const SizedBox(width: AppSpacing.space8),
        Text(
          t == null
              ? '계산할 수 없음'
              : signedScore(double.parse(t.toStringAsFixed(1))),
          style: AppTextStyles.body.copyWith(
            color: t == null ? colors.textSecondary : colors.textBlack,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

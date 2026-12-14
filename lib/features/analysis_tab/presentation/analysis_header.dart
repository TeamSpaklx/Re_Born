import 'package:flutter/material.dart';

import '../../../app/theme/app_assets.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_motion.dart';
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

/// 추세 글자: 차이가 0.05 미만이면 "0"(하이라이트의 "비슷해요"와 같은 기준), 아니면 부호와 소수 한 자리.
/// 비교할 기록이 없으면(null) "계산할 수 없음".
String trendText(double? t) {
  if (t == null) return '계산할 수 없음';
  if (t.abs() < 0.05) return '0';
  final text = t.abs().toStringAsFixed(1);
  return t > 0 ? '+$text' : '-$text';
}

/// 선택한 막대가 아직 값이 있을 때만 그 번호, 아니면 null.
/// 일기를 지우거나 날짜가 바뀌어 그 칸이 비면 선택이 풀린다.
int? validSelection(ScoreSeries series, int? selected) {
  if (selected == null || selected < 0 || selected >= series.buckets.length) {
    return null;
  }
  return series.buckets[selected].average == null ? null : selected;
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

/// 분석 그래프 카드 머리글: "평균", 기간 평균 큰 숫자, 기간·일기 수,
/// 오른쪽 이전·다음 기간 버튼. 애플 건강 앱 상세 화면 머리글을 해석(추정).
class AnalysisHeader extends StatelessWidget {
  const AnalysisHeader({
    super.key,
    required this.series,
    required this.selected,
    required this.onPrevious,
    required this.onNext,
    this.onCalendar,
  });

  final ScoreSeries series;

  /// 달력 버튼(날짜로 이동 바텀시트). null이면 버튼 없음.
  final VoidCallback? onCalendar;

  /// 선택된 막대 번호(없으면 null). 고르면 왼쪽 글자가 흐려진다(툴팁 자리).
  final int? selected;
  final VoidCallback onPrevious;

  /// 지금 기간이면 null(버튼 흐리게).
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final window = series.window;
    final value = series.average;
    final caption = AppTextStyles.caption.copyWith(color: colors.textSecondary);

    // 막대를 고르면 그래프 툴팁이 이 자리에 뜨므로 머리글 전체가 흐려지고
    // 기간 버튼도 눌리지 않는다(툴팁에 가려지므로). 애플 건강 앱 해석.
    final showing = selected == null;
    return IgnorePointer(
      ignoring: !showing,
      child: AnimatedOpacity(
        key: const Key('analysis-header-text'),
        opacity: showing ? 1 : 0,
        duration: AppMotion.fast,
        curve: AppMotion.move,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '평균',
                    style: caption.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: ComponentLayout.analysisHeaderLineGap),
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
                        const SizedBox(
                          width: ComponentLayout.analysisHeaderUnitGap,
                        ),
                        Text(
                          '점',
                          style: AppTextStyles.statUnit.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: ComponentLayout.analysisHeaderLineGap),
                  Text(
                    '${window.rangeLabel} · 일기 ${series.entryCount}개',
                    key: const Key('emotion-score-summary'),
                    style: caption,
                  ),
                ],
              ),
            ),
            if (onCalendar != null)
              _NavButton(
                key: const Key('analysis-calendar'),
                flip: false,
                label: '날짜로 이동',
                icon: AppAssets.phCalendarBlankBold,
                onTap: onCalendar,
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
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    super.key,
    required this.flip,
    required this.label,
    required this.onTap,
    this.icon = AppAssets.ixArrowRight,
  });

  final String icon;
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
      onTap: onTap,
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
                  icon,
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
          trendText(t),
          style: AppTextStyles.body.copyWith(
            color: t == null ? colors.textSecondary : colors.textBlack,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme/app_assets.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/utils/app_haptics.dart';
import 'app_month_picker_sheet.dart';
import 'pressable.dart';

/// 달 머리줄: 왼쪽에 "2026년 11월 ▾", 오른쪽에 ("오늘") `<` `>`.
/// 제목을 누르면 년·월 시트로 바로 간다. 이번 달보다 미래로는 가지 않는다.
/// "오늘"은 다른 달을 볼 때만 화살표 왼쪽에 알약 버튼으로 나타나고, 그래도 제목·화살표 자리는 움직이지 않는다.
/// 기록 탭의 달력과 목록이 같이 쓴다.
class MonthHeader extends StatelessWidget {
  const MonthHeader({
    super.key,
    required this.month,
    required this.today,
    required this.onMonthChanged,
    this.onToday,
    this.earliest,
  });

  /// 보고 있는 달(아무 날짜나 넣으면 그 달).
  final DateTime month;
  final DateTime today;
  final ValueChanged<DateTime> onMonthChanged;

  /// "오늘"을 눌렀을 때. null이면 버튼을 보여 주지 않는다.
  final VoidCallback? onToday;

  /// 년·월 시트에서 고를 수 있는 가장 이른 달(없으면 2년 전).
  final DateTime? earliest;

  static const _todayWidth = 56.0;

  bool get _isThisMonth =>
      month.year == today.year && month.month == today.month;

  Future<void> _pickMonth(BuildContext context) async {
    final picked = await showAppMonthPickerSheet(
      context,
      initial: month,
      latest: today,
      earliest: earliest,
    );
    if (picked != null &&
        (picked.year != month.year || picked.month != month.month)) {
      onMonthChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final canGoNext = DateTime(
      month.year,
      month.month + 1,
    ).isBefore(DateTime(today.year, today.month + 1));
    final title = '${month.year}년 ${month.month}월';
    final showToday = onToday != null && !_isThisMonth;

    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              header: true,
              label: '년·월 고르기, $title',
              excludeSemantics: true,
              onTap: () => _pickMonth(context),
              child: Pressable(
                key: const Key('month-title'),
                feedback: PressFeedback.fade,
                onTap: () => _pickMonth(context),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.sectionTitle.copyWith(
                            color: colors.textBlack,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      // ▾: 상하 가운데가 맞는 Iconsax arrow-right를 아래로 돌려 쓴다.
                      Transform.rotate(
                        angle: math.pi / 2,
                        child: SvgPicture.asset(
                          AppAssets.ixArrowRight,
                          width: 18,
                          height: 18,
                          colorFilter: ColorFilter.mode(
                            colors.textSecondary,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (showToday) _TodayPill(onTap: onToday!),
        _MonthButton(
          label: '이전 달',
          flipped: true,
          onTap: () => onMonthChanged(DateTime(month.year, month.month - 1)),
        ),
        _MonthButton(
          label: '다음 달',
          enabled: canGoNext,
          onTap: () => onMonthChanged(DateTime(month.year, month.month + 1)),
        ),
      ],
    );
  }
}

/// "오늘" 알약 버튼(높이 32, 터치 영역 44). 다른 달을 볼 때만 보인다.
class _TodayPill extends StatelessWidget {
  const _TodayPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: '오늘로 이동',
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        key: const Key('month-today'),
        onTap: () {
          AppHaptics.tap();
          onTap();
        },
        child: SizedBox(
          width: MonthHeader._todayWidth,
          height: AppSpacing.minTouchTarget,
          child: Center(
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.chip,
                borderRadius: AppRadii.pillBorderRadius,
              ),
              child: Text(
                '오늘',
                style: AppTextStyles.button.copyWith(color: colors.textStrong),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    required this.label,
    required this.onTap,
    this.flipped = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool flipped;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                AppHaptics.selection();
                onTap();
              }
            : null,
        child: SizedBox(
          width: AppSpacing.minTouchTarget,
          height: AppSpacing.minTouchTarget,
          child: Center(
            child: Opacity(
              opacity: enabled ? 1 : 0.3,
              child: Transform.rotate(
                angle: flipped ? math.pi : 0,
                child: SvgPicture.asset(
                  AppAssets.chevronSignal,
                  colorFilter: ColorFilter.mode(
                    colors.textBlack,
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

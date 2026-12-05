import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_assets.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/day_part.dart';
import '../../../shared/widgets/app_date_time_picker_sheet.dart';
import '../../../shared/widgets/choice_chip_button.dart';
import '../../../shared/widgets/pressable.dart';

/// 작성 화면의 "언제의 마음인가요?": 위에 "오늘 · 저녁 7:30" 줄(누르면 날짜·시각 휠 시트),
/// 아래에 시간대 칩(아침·점심·저녁·밤, 누르면 그날의 대표 시각). 미래 시각은 고를 수 없다. (추정 디자인)
class RecordedAtPicker extends StatelessWidget {
  const RecordedAtPicker({
    super.key,
    required this.value,
    required this.now,
    required this.onChanged,
    this.compact = false,
  });

  /// true면 시간대 칩 없이 위 줄만 보인다(단계형 작성 화면의 2·3단계).
  final bool compact;

  final DateTime value;
  final DateTime now;
  final ValueChanged<DateTime> onChanged;

  Future<void> _openSheet(BuildContext context) async {
    final picked = await showAppDateTimePickerSheet(
      context,
      title: '언제의 마음인가요?',
      initial: value,
      now: now,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final label =
        '${dateWheelLabel(dateOnly(value), dateOnly(now))} · ${formatDayPartTime(value)}';
    final current = dayPartOf(value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: '기록 시각 바꾸기, $label',
          excludeSemantics: true,
          onTap: () => _openSheet(context),
          child: Pressable(
            key: const Key('recorded-at'),
            onTap: () => _openSheet(context),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.space16,
              ),
              decoration: BoxDecoration(
                color: colors.cardWhite,
                border: Border.all(color: colors.cardBorder),
                borderRadius: BorderRadius.circular(AppRadii.card - 8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      key: const Key('recorded-at-label'),
                      style: AppTextStyles.body.copyWith(
                        color: colors.textBlack,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SvgPicture.asset(
                    AppAssets.phPencilSimpleBold,
                    width: 18,
                    height: 18,
                    colorFilter: ColorFilter.mode(
                      colors.textSecondary,
                      BlendMode.srcIn,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // 단계가 바뀌며 칩 줄이 생기고 없어질 때 툭 바뀌지 않게 높이와 투명도를 함께 바꾼다.
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : AppMotion.normal,
          curve: AppMotion.move,
          alignment: Alignment.topCenter,
          child: AnimatedOpacity(
            opacity: compact ? 0 : 1,
            duration: AppMotion.fast,
            child: compact
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.space12),
                    child: Wrap(
                      spacing: AppSpacing.space8,
                      runSpacing: AppSpacing.space8,
                      children: [
                        for (final part in DayPart.values)
                          ChoiceChipButton(
                            key: Key('day-part-${part.name}'),
                            label: part.label,
                            selected: part == current,
                            // 오늘인데 그 시간대 대표 시각이 아직 안 왔으면 고를 수 없다(지금 시간대는 그대로 둔다).
                            enabled:
                                part == current || !part.on(value).isAfter(now),
                            onTap: () {
                              if (part == current) return;
                              onChanged(part.on(value));
                            },
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../shared/widgets/app_bottom_sheet.dart';
import '../../../shared/widgets/app_text_button.dart';
import '../../entries/models/intensity_level.dart';

/// 감정 강도 선택(1~5단계 기준표). 다섯 칸을 한 줄로 두고(번호 + 단계 이름),
/// 고른 단계의 기준 설명을 아래에 한 줄로 보여 준다. 전체 기준표는 "기준표 보기"로 연다.
/// 고르기 전에는 아무것도 선택되지 않는다.
class IntensitySelector extends StatelessWidget {
  const IntensitySelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int? value;
  final ValueChanged<int> onChanged;

  void _openTable(BuildContext context) {
    final colors = context.colors;
    showAppBottomSheet<void>(
      context,
      title: '감정 강도 기준표',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final l in IntensityLevel.values)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.space12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 84,
                    child: Text(
                      '${l.value} ${l.label}',
                      style: AppTextStyles.button.copyWith(
                        color: colors.textBlack,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l.description,
                      style: AppTextStyles.body.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final picked = IntensityLevel.of(value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final level in IntensityLevel.values) ...[
              if (level != IntensityLevel.values.first)
                const SizedBox(width: AppSpacing.space8),
              Expanded(
                child: _LevelTile(
                  level: level,
                  selected: value == level.value,
                  onTap: () {
                    AppHaptics.selection();
                    onChanged(level.value);
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.space8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  picked == null
                      ? '얼마나 강했는지 1~5 중에서 골라 주세요.'
                      : picked.description,
                  key: const Key('intensity-description'),
                  style: AppTextStyles.body.copyWith(
                    color: picked == null
                        ? colors.textSecondary
                        : colors.textStrong,
                  ),
                ),
              ),
            ),
            AppTextButton(
              key: const Key('intensity-table'),
              label: '기준표 보기',
              color: colors.textSecondary,
              onTap: () => _openTable(context),
            ),
          ],
        ),
      ],
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.level,
    required this.selected,
    required this.onTap,
  });

  final IntensityLevel level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: '${level.value}단계 ${level.label}, ${level.description}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: Key('intensity-${level.value}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          height: 68,
          decoration: BoxDecoration(
            color: colors.cardWhite,
            borderRadius: BorderRadius.circular(AppRadii.card - 8),
            border: Border.all(
              color: selected ? colors.brand : colors.cardBorder,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${level.value}',
                style: AppTextStyles.groupTitle.copyWith(
                  color: selected ? colors.brand : colors.textBlack,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                level.label,
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
                style: AppTextStyles.caption.copyWith(
                  color: selected ? colors.textStrong : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

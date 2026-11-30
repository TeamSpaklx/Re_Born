import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../models/intensity_level.dart';

Future<void> showIntensityLevelGuide(BuildContext context) {
  return showAppBottomSheet<void>(
    context,
    title: '감정 강도 기준표',
    builder: (context) {
      final colors = context.colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final level in IntensityLevel.values)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.space12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 84,
                    child: Text(
                      '${level.value} ${level.label}',
                      style: AppTextStyles.button.copyWith(
                        color: colors.textBlack,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      level.description,
                      style: AppTextStyles.body.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

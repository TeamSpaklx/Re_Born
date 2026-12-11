import 'package:flutter/widgets.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_card.dart';

/// 쓴 일기 본문을 흰 카드 프레임에 담아 보여 준다(제목 "일기"). 기록 결과·상세 화면이 같이 쓴다.
/// 본문이 비어 있으면 아무것도 그리지 않는다.
class DiaryCard extends StatelessWidget {
  const DiaryCard({super.key, required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    final text = body.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    return AppCard.white(
      padding: const EdgeInsets.all(AppSpacing.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '일기',
            style: AppTextStyles.groupTitle.copyWith(color: colors.textBlack),
          ),
          const SizedBox(height: AppSpacing.space12),
          Text(
            text,
            style: AppTextStyles.recordCardSubtitle.copyWith(
              color: colors.textBlack,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }
}

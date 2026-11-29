import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';

/// 온보딩·가입 단계 진행 막대: 가는 회색 줄 위에 핑크가 [current]/[total]만큼 차오른다.
class StepProgressBar extends StatelessWidget {
  const StepProgressBar({super.key, required this.current, required this.total})
    : assert(total > 0);

  /// 지금 단계(1부터).
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: '$total단계 중 $current단계',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        // 폭을 꽉 채운다(안 그러면 Stack이 채워진 부분 폭으로 줄어 가운데에 놓인다).
        child: SizedBox(
          width: double.infinity,
          height: 4,
          child: Stack(
            children: [
              // 라이트 배경(#F2F2F4)과 `chip`이 거의 같아 트랙이 안 보여서, 두 테마 모두 보이는 옅은 회색을 쓴다.
              Positioned.fill(
                child: ColoredBox(
                  color: colors.textSecondary.withValues(alpha: 0.2),
                ),
              ),
              AnimatedFractionallySizedBox(
                duration: AppMotion.normal,
                curve: AppMotion.move,
                heightFactor: 1,
                widthFactor: (current / total).clamp(0, 1).toDouble(),
                alignment: Alignment.centerLeft,
                child: ColoredBox(color: colors.brand),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

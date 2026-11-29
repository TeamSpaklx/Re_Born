import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/utils/app_haptics.dart';

/// 고르는 알약 버튼 (감정, 강도, 영향 요인, 시간대 선택). 임시 디자인: 홈의 칩·버튼 값으로 조합.
/// [leading]은 글자 앞에 붙는 이모지, [onLongPress]는 길게 눌렀을 때(직접 만든 요인 지우기 등),
/// [enabled]가 false면 흐리게 보이고 눌리지 않는다.
class ChoiceChipButton extends StatelessWidget {
  const ChoiceChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
    this.onLongPress,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? leading;
  final VoidCallback? onLongPress;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      onLongPress: onLongPress,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                AppHaptics.selection();
                onTap();
              }
            : null,
        onLongPress: onLongPress == null
            ? null
            : () {
                AppHaptics.tap();
                onLongPress!();
              },
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? colors.cta : colors.chip,
              borderRadius: AppRadii.pillBorderRadius,
            ),
            child: Text(
              leading == null ? label : '$leading $label',
              style: AppTextStyles.button.copyWith(
                color: selected ? colors.onCta : colors.textStrong,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

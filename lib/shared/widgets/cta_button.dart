import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/utils/app_haptics.dart';
import 'pressable.dart';

/// 버튼 모양. 화면당 주요 행동(primary)은 하나만 둔다.
enum CtaVariant {
  /// 분홍 #FF80A6 + 흰 글자: 화면의 주요 행동 ("저장"). Figma CTA `862:2951`.
  primary,

  /// 연한 핑크 + 검정 글자: 기록 카드처럼 카드 안의 부드러운 주요 행동.
  soft,

  /// 반투명 회색 + 진한 글자: 보조 행동 ("취소", "나중에").
  secondary,

  /// 연한 빨강 + 빨간 글자: 되돌릴 수 없는 행동 ("삭제").
  destructive,
}

/// 주요 버튼. Figma CTA(`862:2951`)처럼 알약 모양이고 폭은 부모를 채운다.
/// 글자는 높이 60 이상이면 18 SemiBold(Figma CTA), 52 이상이면 16, 그보다 낮으면 14다.
/// 하단 고정 버튼은 높이 60([BottomCtaBar]), 카드 안 버튼은 자리에 맞춘 높이(44·48·52)를 쓴다.
/// [onPressed]가 null이면 비활성(흐리게). 비활성 버튼을 누르면 좌우로 흔들리고 오류 햅틱이 울린다
/// (아직 할 수 없다는 것을 알린다. 움직임 줄이기 설정이면 흔들지 않고 햅틱만). 눌리면 살짝 흐려진다(머티리얼 번짐 없음).
class CtaButton extends StatefulWidget {
  const CtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.height,
    this.variant = CtaVariant.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;
  final CtaVariant variant;

  @override
  State<CtaButton> createState() => _CtaButtonState();
}

class _CtaButtonState extends State<CtaButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: AppMotion.shake,
  );

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _press() {
    AppHaptics.tap();
    widget.onPressed!();
  }

  void _pressDisabled() {
    AppHaptics.error();
    if (MediaQuery.disableAnimationsOf(context)) return;
    _shake.forward(from: 0);
  }

  /// 흔들기 위치: 사인파 [AppMotion.shakeCycles]번 왕복, 끝으로 갈수록 줄어든다.
  double _shakeOffset(double t) =>
      math.sin(t * math.pi * 2 * AppMotion.shakeCycles) *
      AppMotion.shakeDistance *
      (1 - t);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = widget.onPressed != null;
    final (fill, text) = switch (widget.variant) {
      CtaVariant.primary => (colors.ctaPrimary, colors.onCta),
      CtaVariant.soft => (colors.ctaSoft, colors.onCtaSoft),
      CtaVariant.secondary => (colors.ctaSecondary, colors.textStrong),
      CtaVariant.destructive => (colors.dangerTile, colors.danger),
    };
    final height = widget.height;
    final style = height >= ComponentLayout.ctaLargeTextMinHeight
        ? AppTextStyles.ctaLarge
        : height >= ComponentLayout.ctaMediumTextMinHeight
        ? AppTextStyles.buttonLarge
        : AppTextStyles.button;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: enabled ? _press : null,
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) => Transform.translate(
          offset: Offset(_shakeOffset(_shake.value), 0),
          child: child,
        ),
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.4,
          duration: AppMotion.fast,
          child: Pressable(
            onTap: enabled ? _press : _pressDisabled,
            // 비활성일 때는 눌림(줄어듦·흐려짐) 반응 없이 흔들기만.
            feedback: enabled ? PressFeedback.scale : PressFeedback.none,
            child: Container(
              height: height,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: AppRadii.pillBorderRadius,
              ),
              child: Text(widget.label, style: style.copyWith(color: text)),
            ),
          ),
        ),
      ),
    );
  }
}

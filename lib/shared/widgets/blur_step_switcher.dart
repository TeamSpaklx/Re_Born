import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../../app/theme/app_motion.dart';
import '../../app/theme/spring_curve.dart';

/// 여러 단계로 된 화면에서 단계가 바뀔 때 쓰는 전환: 지금 단계는 블러로 녹아 짧게 사라지고,
/// 다음 단계는 조금 늦게 블러가 걷히며 스프링으로 제자리에 맺힌다(겹치는 시간이 짧아 두 단계가 한꺼번에 보이지 않는다).
///
/// - [stepKey]가 바뀌면 전환한다. 제목과 본문을 각각 감싸도 같은 시간·곡선이라 한 덩어리로 움직인다.
/// - [direction]: 1이면 앞으로(나가는 쪽은 왼쪽, 들어오는 쪽은 오른쪽에서), -1이면 뒤로(반대).
/// - 블러는 전환 중에만 켜진다. 움직임 줄이기 설정이면 블러·이동 없이 짧은 페이드만.
/// - 나가는 단계는 눌리지 않고 스크린 리더에도 읽히지 않는다.
class BlurStepSwitcher extends StatelessWidget {
  const BlurStepSwitcher({
    super.key,
    required this.stepKey,
    required this.direction,
    required this.child,
    this.alignment = Alignment.topLeft,
    this.delay = 0,
  });

  final Object stepKey;
  final int direction;
  final Widget child;
  final AlignmentGeometry alignment;

  /// 들어오기를 이만큼(전체 길이 대비) 늦게 시작한다. 제목은 0, 본문은 [AppMotion.stepStagger]로 주면
  /// 위에서 아래로 이어 들어온다. 나가기는 모두 같이 시작한다(누르는 즉시 반응).
  final double delay;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final current = ValueKey<Object>(stepKey);
    final inStart = AppMotion.stepInStart + delay;
    // 들어오기 구간(전체의 inStart~끝) 동안 따라가는 스프링(튕김 없음).
    final inCurve = SpringCurve(
      response: 0.35,
      duration: AppMotion.stepTransition * (1 - inStart),
    );
    return AnimatedSwitcher(
      duration: reduceMotion
          ? AppMotion.stepFadeReduced
          : AppMotion.stepTransition,
      layoutBuilder: (currentChild, previous) =>
          Stack(alignment: alignment, children: [...previous, ?currentChild]),
      transitionBuilder: (child, animation) {
        final incoming = child.key == current;
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final v = animation.value;
            final double opacity;
            final double blur;
            final double dx;
            if (reduceMotion) {
              opacity = v;
              blur = 0;
              dx = 0;
            } else if (incoming) {
              // 0→1로 흐르는 시간 중 inStart부터. 위치·블러는 스프링,
              // 투명도는 앞쪽에서 먼저 차올라 "맺히기 전에 이미 보이는" 느낌을 준다.
              final raw = ((v - inStart) / (1 - inStart)).clamp(0.0, 1.0);
              final p = inCurve.transform(raw);
              opacity = AppMotion.stepInFadeCurve.transform(
                (raw / AppMotion.stepInFadePortion).clamp(0.0, 1.0),
              );
              blur = AppMotion.stepBlur * (1 - p).clamp(0.0, 1.0);
              dx = direction * AppMotion.stepInShift * (1 - p);
            } else {
              // 나가는 쪽은 1→0으로 거꾸로 흐른다: 지난 시간 = 1 − v.
              final raw = ((1 - v) / AppMotion.stepOutEnd).clamp(0.0, 1.0);
              final p = AppMotion.stepOutCurve.transform(raw);
              opacity = 1 - p;
              blur = AppMotion.stepBlur * p;
              dx = -direction * AppMotion.stepOutShift * p;
            }
            Widget result = Opacity(opacity: opacity, child: child);
            result = ImageFiltered(
              enabled: blur > 0.01,
              imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: result,
            );
            result = Transform.translate(offset: Offset(dx, 0), child: result);
            // 들어오던 것이 나가는 쪽이 되어도 위젯 구조가 같아야 안쪽 상태가 유지된다.
            return IgnorePointer(
              ignoring: !incoming,
              child: ExcludeSemantics(excluding: !incoming, child: result),
            );
          },
        );
      },
      child: KeyedSubtree(key: current, child: child),
    );
  }
}

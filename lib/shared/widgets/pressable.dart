import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../../app/theme/app_motion.dart';

/// [Pressable]이 눌렸을 때 보여 주는 반응.
enum PressFeedback {
  /// 살짝 줄어들고 약하게 흐려진다. 버튼·카드·칩처럼 떠 있는 요소.
  scale,

  /// 흐려지기만 한다. 화면 폭 목록 행·글자 버튼(iOS 목록 행과 텍스트 버튼은 줄지 않는다).
  fade,

  /// 보이는 반응 없음(비활성 버튼의 흔들기처럼 따로 반응을 그리는 곳).
  none,
}

/// 눌림에 반응하는 탭 영역. 머티리얼 `InkWell`의 번짐(리플) 대신 쓴다.
///
/// - 손가락이 **닿는 순간** 반응한다(스크롤 안에서도 100ms를 기다리지 않는다).
/// - 눌림·놓임은 스프링이라 중간에 다시 누르거나 떼도 **지금 값·속도에서 이어진다**(처음부터 다시 시작하지 않음).
/// - [PressFeedback.scale]은 긴 변 기준 약 6pt 줄어든다(큰 요소는 덜, 작은 요소는 조금 더, [AppMotion.pressShrink]).
/// - 스크롤이 시작되면 눌림이 덜 된 상태에서 부드럽게 풀린다. [onTap]은 손을 뗄 때 불린다.
/// - 움직임 줄이기 설정이면 줄어들지 않고 흐려지기만 한다. [onTap]이 null이면 반응하지 않는다.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    this.onLongPress,
    this.feedback = PressFeedback.scale,
    this.pressedOpacity = AppMotion.pressedOpacity,
    this.behavior = HitTestBehavior.opaque,
  });

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final PressFeedback feedback;
  final double pressedOpacity;
  final HitTestBehavior behavior;

  /// 크기 [size]인 요소가 눌렸을 때의 배율.
  static double scaleFor(Size size) {
    final longest = math.max(size.width, size.height);
    if (longest <= 0) return 1;
    return (1 - AppMotion.pressShrink / longest).clamp(
      AppMotion.pressScaleMin,
      AppMotion.pressScaleMax,
    );
  }

  @override
  State<Pressable> createState() => PressableState();
}

/// 테스트에서 눌림 정도([amount])를 읽을 수 있게 공개한다.
class PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  /// 0(놓임)~1(눌림). 스프링이라 잠깐 범위를 벗어날 수 있어 unbounded.
  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
  );
  double _pressedScale = 1;

  double get amount => _press.value;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _animateTo(double target, SpringDescription spring) {
    // 누르는 동안 이 위젯이 사라지면(예: 담은 제안 카드가 다음 제안으로 바뀜) 손을 뗄 때
    // 이미 버린 컨트롤러를 건드리게 되므로 아무것도 하지 않는다.
    if (!mounted) return;
    _press.animateWith(
      SpringSimulation(spring, _press.value, target, _press.velocity),
    );
  }

  void _down(PointerDownEvent _) {
    if (!_enabled || widget.feedback == PressFeedback.none) return;
    final size = context.size;
    _pressedScale = size == null ? 1 : Pressable.scaleFor(size);
    _animateTo(1, AppMotion.pressDownSpring);
  }

  void _up() {
    if (_press.value == 0 && !_press.isAnimating) return;
    _animateTo(0, AppMotion.pressUpSpring);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final scales = widget.feedback == PressFeedback.scale && !reduceMotion;
    return Listener(
      behavior: widget.behavior,
      onPointerDown: _down,
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        // 스크롤 등 다른 동작이 이기면 눌림을 푼다.
        onTapCancel: _up,
        child: AnimatedBuilder(
          animation: _press,
          builder: (context, child) {
            // 위젯 구조는 늘 같게 둔다(감싸는 위젯이 바뀌면 안쪽 상태가 초기화된다).
            final t = _press.value.clamp(0.0, 1.0);
            return Transform.scale(
              scale: scales ? 1 - t * (1 - _pressedScale) : 1,
              child: Opacity(
                opacity: 1 - t * (1 - widget.pressedOpacity),
                child: child,
              ),
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}

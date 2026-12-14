import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// 시간 길이가 정해진 전환(`AnimatedSwitcher` 등)에 스프링 느낌을 주는 곡선.
///
/// Apple식 값([response]: 목표에 닿는 대략의 초, [dampingRatio]: 1이면 튕김 없음)으로 만든 스프링을
/// [duration] 동안 따라간다. 끝에서 값이 정확히 1이 되도록 마지막 위치로 나눠 맞춘다.
/// stiffness = (2π/response)², damping = 4π·ratio/response, mass = 1.
class SpringCurve extends Curve {
  const SpringCurve({
    required this.response,
    required this.duration,
    this.dampingRatio = 1,
  });

  final double response;
  final double dampingRatio;

  /// 이 곡선이 쓰이는 구간의 실제 길이.
  final Duration duration;

  SpringSimulation _simulation() => SpringSimulation(
    SpringDescription(
      mass: 1,
      stiffness: math.pow(2 * math.pi / response, 2).toDouble(),
      damping: 4 * math.pi * dampingRatio / response,
    ),
    0,
    1,
    0,
  );

  @override
  double transformInternal(double t) {
    final sim = _simulation();
    final seconds = duration.inMicroseconds / Duration.microsecondsPerSecond;
    final end = sim.x(seconds);
    if (end == 0) return t;
    return sim.x(t * seconds) / end;
  }
}

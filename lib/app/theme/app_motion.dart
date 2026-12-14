import 'dart:math' as math;

import 'package:flutter/animation.dart';

/// 움직임의 길이와 곡선. 화면 코드에 `Duration(milliseconds: …)`를 직접 쓰지 않고 이 값을 쓴다
/// (docs/DESIGN_SYSTEM.md 5장). 값은 토스 같은 앱의 느낌(짧고 부드러움)을 참고한 **추정**이다.
abstract final class AppMotion {
  /// 홈 인사말: 글자마다 시작을 늦추고 흐림을 걷어 낸다.
  static const greetingLetter = Duration(milliseconds: 400);
  static const greetingStagger = Duration(milliseconds: 25);
  static const greetingBlur = 6.0;
  static const greetingTravel = 12.0;

  /// 눌림 반응(불투명도).
  static const press = Duration(milliseconds: 100);

  /// 토글·칩 선택·체크·세그먼트 이동처럼 작은 요소의 상태 변화.
  static const fast = Duration(milliseconds: 200);

  /// 바텀시트·모달·화면 전환·카드 펼침.
  static const normal = Duration(milliseconds: 300);

  /// 맨 위로 스크롤처럼 긴 이동.
  static const slow = Duration(milliseconds: 500);

  /// 나타날 때(감속), 사라질 때(가속), 위치가 바뀔 때.
  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;
  static const move = Curves.easeInOutCubic;

  /// 여러 단계 화면(기록 작성)에서 단계를 바꿀 때: 지금 단계는 블러로 녹아 나가고 다음 단계는 블러가 걷히며 맺힌다.
  /// 나가기는 누르는 즉시 시작해 앞 [stepOutEnd] 구간(약 170ms) 동안 감속(easeOut)으로 빠지고,
  /// 들어오기는 [stepInStart]부터 위치·블러는 스프링으로, 투명도는 그 앞쪽 [stepInFadePortion] 동안 먼저 차오른다.
  /// [stepStagger]만큼 본문이 제목보다 늦게 들어와 위에서 아래로 이어지는 느낌을 준다. (추정, 토스 단계 전환 느낌)
  static const stepTransition = Duration(milliseconds: 420);
  static const stepOutEnd = 0.4;
  static const stepInStart = 0.1;
  static const stepInFadePortion = 0.55;
  static const stepStagger = 0.06;
  static const stepBlur = 6.0; // 홈 인사말 블러(greetingBlur)와 같은 값
  static const stepOutShift = 12.0;
  static const stepInShift = 20.0;
  static const stepOutCurve = Curves.easeOutCubic;
  static const stepInFadeCurve = Curves.easeOut;

  /// 움직임 줄이기 설정일 때 단계 전환(페이드만).
  static const stepFadeReduced = Duration(milliseconds: 150);

  /// 바텀시트를 끌다 놓았을 때 제자리로 돌아오는 스프링(살짝 덜 튕기는 정도, 추정).
  static const sheetSpring = SpringDescription(
    mass: 1,
    stiffness: 400,
    damping: 34, // 감쇠 비율 ≈ 0.85 (2·√(1·400) = 40의 0.85배)
  );

  /// 달력처럼 한 장씩 넘기는 화면: 손을 뗀 속도를 이어받아 튕김 없이(감쇠 비율 1.0) 약 0.35초에 자리 잡는다(추정).
  /// stiffness = (2π / 0.35)² ≈ 322, damping = 2·√322 ≈ 36.
  static const pageSpring = SpringDescription(
    mass: 1,
    stiffness: 322,
    damping: 36,
  );

  /// 넘길 수 없는 쪽으로 끌 때의 고무줄 저항 계수(iOS 0.55).
  static const rubberBand = 0.55;

  /// 화면을 오른쪽으로 밀어 뒤로 갈 때: 이 속도(화면 폭/초) 이상으로 튕기면 위치와 상관없이 뒤로 간다(iOS 기본값).
  static const swipeBackFlingVelocity = 1.0;

  /// 뒤로 밀다 놓았을 때 남은 거리를 마저 가는 최소 시간.
  static const swipeBackMinDuration = Duration(milliseconds: 100);

  /// 당겨서 새로고침 스피너를 최소한 이만큼은 보여 준다(데이터가 즉시 와도 번쩍 사라지지 않게, 추정).
  static const refreshMinDuration = Duration(milliseconds: 600);

  /// 비활성 버튼을 눌렀을 때 좌우로 흔들기: 전체 길이, 최대 이동 거리, 왕복 횟수(추정, iOS 비밀번호 틀림 흔들기 느낌).
  static const shake = Duration(milliseconds: 400);
  static const shakeDistance = 8.0;
  static const shakeCycles = 3;

  /// 눌렸을 때 불투명도. 크기도 같이 줄어들므로 흐려짐은 약하게.
  static const pressedOpacity = 0.85;

  /// 눌렸을 때 긴 변이 줄어드는 양(pt). 배율 = 1 − pressShrink / 긴 변을 [pressScaleMin, pressScaleMax]로 자른다.
  /// 화면 폭 버튼(약 350)은 약 0.983, 작은 칩은 0.94 — 큰 것은 덜, 작은 것은 조금 더 줄어 체감이 비슷하다. (추정)
  static const pressShrink = 6.0;
  static const pressScaleMin = 0.94;
  static const pressScaleMax = 0.985;

  /// Apple식 스프링 값(response: 목표에 닿는 데 걸리는 대략의 초, dampingRatio: 1이면 튕김 없음)을
  /// Flutter [SpringDescription]으로 바꾼다. stiffness = (2π/response)², damping = 4π·ratio/response, mass = 1.
  static SpringDescription spring({
    required double response,
    double dampingRatio = 1,
  }) => SpringDescription(
    mass: 1,
    stiffness: math.pow(2 * math.pi / response, 2).toDouble(),
    damping: 4 * math.pi * dampingRatio / response,
  );

  /// 눌림: 닿는 순간 빠르게 줄어든다. 놓임: 현재 값에서 부드럽게 돌아온다. 둘 다 튕김 없음(iOS 버튼 느낌, 추정).
  static final pressDownSpring = spring(response: 0.15);
  static final pressUpSpring = spring(response: 0.3);
}

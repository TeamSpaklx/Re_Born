import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../platform/android_haptics.dart';

/// 앱에서 쓰는 햅틱(진동) 피드백. 종류를 한 곳에서 정해서 화면마다 같은 느낌을 낸다.
///
/// - iOS: `HapticFeedback`(Taptic Engine)이 그대로 잘 느껴진다.
/// - Android: 기본 `HapticFeedback`이 기기에 따라 거의 안 느껴져서 [AndroidHaptics]로
///   기기 기본 효과를 재생한다. 네이티브를 못 부르면 기본 `HapticFeedback`으로 대신한다.
abstract final class AppHaptics {
  /// 탭 바에서 다른 탭으로 바꿀 때처럼 "선택이 바뀜".
  static Future<void> selection() =>
      _play('selection', HapticFeedback.selectionClick);

  /// 버튼·링크를 눌렀을 때 가벼운 톡.
  static Future<void> tap() => _play('tap', HapticFeedback.lightImpact);

  /// 기록 저장처럼 "해냈다"를 알릴 때 한 번 묵직하게. Android는 기기 기본 클릭 효과를 쓴다.
  static Future<void> success() =>
      defaultTargetPlatform == TargetPlatform.android
      ? _play('tap', HapticFeedback.mediumImpact)
      : HapticFeedback.mediumImpact();

  /// 막힌 동작(비활성 버튼을 눌렀을 때 등): "안 돼요"를 알리는 오류 진동.
  /// iOS는 오류 알림 햅틱(짧게 두세 번), Android는 기기 기본 더블 클릭 효과.
  static Future<void> error() =>
      _play('error', HapticFeedback.errorNotification);

  /// 감정 강도(1~5단계)를 골랐을 때: 단계가 높을수록 묵직하게.
  /// 1 가장 가벼운 틱 → 2 가벼움 → 3 중간 → 4 묵직함 → 5 묵직하게 두 번(압도됨).
  /// Android는 네이티브가 기기 진동 세기를 단계에 맞춰 고른다.
  static Future<void> intensity(int level) {
    final clamped = level.clamp(1, 5);
    return _play(
      'intensity',
      () => _intensityFallback(clamped),
      {'level': clamped},
    );
  }

  /// 5단계의 두 번째 진동까지의 간격(첫 진동과 하나로 뭉개지지 않을 만큼).
  static const _secondHitGap = Duration(milliseconds: 90);

  static Future<void> _intensityFallback(int level) async {
    switch (level) {
      case 1:
        await HapticFeedback.selectionClick();
      case 2:
        await HapticFeedback.lightImpact();
      case 3:
        await HapticFeedback.mediumImpact();
      case 4:
        await HapticFeedback.heavyImpact();
      default:
        await HapticFeedback.heavyImpact();
        await Future<void>.delayed(_secondHitGap);
        await HapticFeedback.heavyImpact();
    }
  }

  static Future<void> _play(
    String kind,
    Future<void> Function() fallback, [
    Object? arguments,
  ]) async {
    if (defaultTargetPlatform == TargetPlatform.android &&
        await AndroidHaptics.play(kind, arguments)) {
      return;
    }
    await fallback();
  }
}

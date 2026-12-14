import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart';

/// 다음 콜드 스타트의 시스템 스플래시도 앱에서 고른 화면 모드를 쓰도록 한다.
abstract final class AndroidThemeMode {
  static const _channel = MethodChannel('reborn/theme_mode');

  static Future<void> apply(ThemeMode mode) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setThemeMode', mode.name);
    } on MissingPluginException {
      // 네이티브 채널이 없는 테스트·핫 리로드에서는 Flutter 화면 모드를 유지한다.
    } on PlatformException {
      // 시스템 시작 화면 동기화 실패가 앱 진입·설정 변경을 막지는 않는다.
    }
  }
}

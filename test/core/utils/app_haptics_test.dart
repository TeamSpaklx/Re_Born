import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/core/utils/app_haptics.dart';
import 'package:reborn_app/features/entries/models/intensity_level.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const native = MethodChannel('reborn/haptics');

  late List<String> nativeCalls;
  late List<Object?> nativeArgs;
  late List<Object?> systemCalls;

  setUp(() {
    nativeCalls = [];
    nativeArgs = [];
    systemCalls = [];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        systemCalls.add(call.arguments);
      }
      return null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    messenger.setMockMethodCallHandler(native, null);
  });

  void mockNative() {
    messenger.setMockMethodCallHandler(native, (call) async {
      nativeCalls.add(call.method);
      nativeArgs.add(call.arguments);
      return null;
    });
  }

  test('Android: 기기 기본 효과(네이티브)로 재생하고 Flutter 기본 햅틱은 부르지 않는다', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    mockNative();

    await AppHaptics.selection();
    await AppHaptics.tap();

    expect(nativeCalls, ['selection', 'tap']);
    expect(systemCalls, isEmpty);
  });

  test('Android: 네이티브가 없으면 Flutter 기본 햅틱으로 대신한다', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    await AppHaptics.selection();
    await AppHaptics.tap();

    expect(systemCalls, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.lightImpact',
    ]);
  });

  test('iOS: 네이티브 채널 없이 Flutter 기본 햅틱(Taptic Engine)을 쓴다', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    mockNative();

    await AppHaptics.selection();
    await AppHaptics.tap();

    expect(nativeCalls, isEmpty);
    expect(systemCalls, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.lightImpact',
    ]);
  });

  test('오류 햅틱: iOS는 오류 알림 햅틱, Android는 네이티브 error(더블 클릭)', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    mockNative();
    await AppHaptics.error();
    expect(nativeCalls, isEmpty);
    expect(systemCalls, ['HapticFeedbackType.errorNotification']);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    systemCalls.clear();
    await AppHaptics.error();
    expect(nativeCalls, ['error']);
    expect(systemCalls, isEmpty);
  });

  test('강도 햅틱(iOS): 1단계는 가장 가볍고 5단계로 갈수록 묵직해진다', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    mockNative();

    for (final level in IntensityLevel.values) {
      await AppHaptics.intensity(level.value);
    }

    expect(nativeCalls, isEmpty);
    expect(systemCalls, [
      'HapticFeedbackType.selectionClick', // 1 감지됨
      'HapticFeedbackType.lightImpact', // 2 의식됨
      'HapticFeedbackType.mediumImpact', // 3 영향 있음
      'HapticFeedbackType.heavyImpact', // 4 크게 영향
      'HapticFeedbackType.heavyImpact', // 5 압도됨: 묵직하게 두 번
      'HapticFeedbackType.heavyImpact',
    ]);
  });

  test('강도 햅틱(Android): 네이티브에 단계를 넘겨 세기를 고르게 한다', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    mockNative();

    await AppHaptics.intensity(IntensityLevel.detected.value);
    await AppHaptics.intensity(IntensityLevel.overwhelming.value);

    expect(nativeCalls, ['intensity', 'intensity']);
    expect(nativeArgs, [
      {'level': 1},
      {'level': 5},
    ]);
    expect(systemCalls, isEmpty);
  });

  test('강도 햅틱(Android): 네이티브가 없으면 iOS와 같은 Flutter 기본 햅틱으로 대신한다', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    await AppHaptics.intensity(IntensityLevel.strong.value);

    expect(systemCalls, ['HapticFeedbackType.heavyImpact']);
  });
}

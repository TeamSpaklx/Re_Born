import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_theme.dart';
import 'package:reborn_app/features/record/presentation/intensity_selector.dart';

void main() {
  late List<Object?> haptics;

  setUp(() {
    haptics = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('강도를 고르면 단계에 맞는 세기로 진동한다(1 가볍게 → 4 묵직하게)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => IntensitySelector(
              value: picked,
              onChanged: (v) => setState(() => picked = v),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('intensity-1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('intensity-4')));
    await tester.pump();

    expect(picked, 4);
    expect(haptics, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.heavyImpact',
    ]);
    debugDefaultTargetPlatformOverride = null;
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/app.dart';
import 'package:reborn_app/app/main_shell.dart';
import 'package:reborn_app/app/router.dart';
import 'package:reborn_app/shared/widgets/app_bottom_nav_bar.dart';
import 'package:reborn_app/features/all/presentation/all_screen.dart';
import 'package:reborn_app/features/home/presentation/today_screen.dart';
import 'package:reborn_app/features/record/presentation/record_form_screen.dart';
import 'package:reborn_app/features/record/presentation/record_screen.dart';
import 'package:reborn_app/features/analysis_tab/presentation/analysis_screen.dart';

void main() {
  /// 하단 탭 바의 라벨 (탭 화면의 제목과 글자가 같을 수 있어 탭 바 안에서만 찾는다).
  Finder navTab(String label) => find.descendant(
    of: find.byType(AppBottomNavBar),
    matching: find.text(label),
  );

  /// 햅틱 호출을 기록한다 (`HapticFeedback.xxx`는 platform 채널의 `HapticFeedback.vibrate`).
  /// 울린 햅틱 종류(`selection`·`tap`). Android는 앱 채널(`reborn/haptics`), iOS는 Flutter 기본 햅틱으로 간다.
  late List<String> haptics;
  const nativeHaptics = MethodChannel('reborn/haptics');
  const flutterKinds = {
    'HapticFeedbackType.selectionClick': 'selection',
    'HapticFeedbackType.lightImpact': 'tap',
  };

  setUp(() {
    haptics = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(flutterKinds[call.arguments] ?? '${call.arguments}');
          }
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(nativeHaptics, (call) async {
          haptics.add(call.method);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(nativeHaptics, null);
  });

  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: RebornApp()));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MainShell)));
  }

  String currentPath(ProviderContainer container) {
    return container
        .read(routerProvider)
        .routeInformationProvider
        .value
        .uri
        .path;
  }

  testWidgets('로그인 없이 투데이 탭에서 시작한다', (tester) async {
    final container = await pumpApp(tester);

    expect(currentPath(container), AppRoutes.today);
    expect(find.byType(TodayScreen), findsOneWidget);
    for (final label in ['홈', '분석', '기록', '마이']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('탭을 누르면 해당 화면으로 이동한다', (tester) async {
    final container = await pumpApp(tester);

    await tester.tap(navTab('분석'));
    await tester.pumpAndSettle();
    expect(currentPath(container), AppRoutes.analysis);
    expect(find.byType(AnalysisScreen), findsOneWidget);

    await tester.tap(navTab('기록'));
    await tester.pumpAndSettle();
    expect(currentPath(container), AppRoutes.record);
    expect(find.byType(RecordScreen), findsOneWidget);

    await tester.tap(navTab('마이'));
    await tester.pumpAndSettle();
    expect(currentPath(container), AppRoutes.all);
    expect(find.byType(AllScreen), findsOneWidget);

    await tester.tap(navTab('홈'));
    await tester.pumpAndSettle();
    expect(currentPath(container), AppRoutes.today);
  });

  testWidgets('"감정 기록하기"는 기록 탭을 거치지 않고 작성 화면을 바로 연다', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('감정 기록하기'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormScreen), findsOneWidget);
    expect(find.text('지금 어떤 마음인가요?'), findsOneWidget);
  });

  testWidgets('홈에서 감정 캐릭터를 누르면 그 감정을 고른 채 작성 화면이 열린다', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('home-emotion-sadness')));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormScreen), findsOneWidget);
    expect(
      tester.getSemantics(find.byKey(const Key('emotion-sadness'))),
      containsSemantics(isSelected: true),
    );

    // 그대로 끝까지 저장하면 슬픔으로 저장된다.
    await tester.ensureVisible(find.byKey(const Key('intensity-2')));
    await tester.tap(find.byKey(const Key('intensity-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('record-next')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('factor-공부')));
    await tester.tap(find.byKey(const Key('factor-공부')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('record-next')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('record-body')), '홈에서 고른 감정');
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('슬픔'), findsWidgets);
    expect(find.text('강도 2단계 · 의식됨'), findsOneWidget);
  });

  testWidgets('다른 탭으로 바꿀 때만 선택 햅틱이 울린다', (tester) async {
    await pumpApp(tester);

    await tester.tap(navTab('분석'));
    await tester.pumpAndSettle();
    expect(haptics, ['selection']);

    await tester.tap(navTab('분석')); // 같은 탭을 다시 누르면 울리지 않는다
    await tester.pumpAndSettle();
    expect(haptics, hasLength(1));
  });

  testWidgets('버튼을 누르면 가벼운 햅틱이 울린다', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('감정 기록하기'));
    await tester.pumpAndSettle();
    expect(haptics, ['tap']);
  });

  testWidgets('분석·기록·마이 탭은 각자의 화면을 보여 준다', (tester) async {
    await pumpApp(tester);

    final screens = {
      '분석': find.byType(AnalysisScreen),
      '기록': find.byType(RecordScreen),
      '마이': find.byType(AllScreen),
    };
    for (final entry in screens.entries) {
      await tester.tap(navTab(entry.key));
      await tester.pumpAndSettle();
      expect(entry.value, findsOneWidget, reason: entry.key);
    }
  });

  testWidgets('시스템 글자 크기를 키워도 앱 글자 배율은 1.0이다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpApp(tester);

    final context = tester.element(find.byType(MainShell));
    expect(MediaQuery.textScalerOf(context).scale(10), 10);
  });
}

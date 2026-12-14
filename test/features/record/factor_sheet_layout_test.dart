import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_theme.dart';
import 'package:reborn_app/app/theme/app_assets.dart';
import 'package:reborn_app/features/entries/models/factor.dart';
import 'package:reborn_app/features/record/presentation/factor_picker.dart';
import 'package:reborn_app/shared/widgets/bottom_cta_bar.dart';
import 'package:reborn_app/shared/widgets/page_scaffold.dart';
import 'package:reborn_app/shared/widgets/tinted_svg.dart';

void main() {
  const captureKey = Key('capture');

  Future<void> openSheet(WidgetTester tester, double width) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 850);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: PageScaffold(
              title: '기록 수정',
              body: FactorPicker(selected: const [], onChanged: (_) {}),
              bottom: BottomCtaBar(label: '저장', onPressed: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('factor-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('factor-icon-preview')));
    await tester.pumpAndSettle();
  }

  for (final width in [360.0, 384.0, 402.0, 427.0]) {
    testWidgets('폭 $width: 이모지 첫 행은 입력 영역 양끝에 맞고 선택·저장할 수 있다', (tester) async {
      await openSheet(tester, width);
      final first = tester.getRect(
        find.byKey(Key('factor-icon-${Factor.iconChoices.first}')),
      );
      final row = [
        for (final emoji in Factor.iconChoices)
          tester.getRect(find.byKey(Key('factor-icon-$emoji'))),
      ].where((rect) => (rect.top - first.top).abs() < 1).toList();
      final button = tester.getRect(find.byKey(const Key('factor-add-save')));
      expect(first.left, closeTo(button.left, 0.5));
      expect(
        row.last.right,
        closeTo(button.right, 0.5),
        reason: '격자 오른쪽에 불필요한 빈 공간이 남지 않는다',
      );
      expect(
        row.every((rect) => rect.width >= 44 && rect.height >= 44),
        isTrue,
      );
      await tester.tap(find.byKey(const Key('factor-icon-🎵')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('factor-add-field')), '동아리');
      await tester.tap(find.byKey(const Key('factor-add-save')));
      await tester.pumpAndSettle();
      expect(find.text('요인 직접 추가'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('+ 아이콘으로 직접 이모지를 입력하고 요인을 추가할 수 있다', (tester) async {
    await openSheet(tester, 360);
    final custom = find.byKey(const Key('factor-icon-custom'));
    expect(
      find.descendant(
        of: custom,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TintedSvg && widget.asset == AppAssets.phPlusBold,
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(custom);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('factor-icon-field')), '🦋');
    await tester.enterText(find.byKey(const Key('factor-add-field')), '산책');
    await tester.ensureVisible(find.byKey(const Key('factor-add-save')));
    await tester.tap(find.byKey(const Key('factor-add-save')));
    await tester.pumpAndSettle();
    expect(find.text('요인 직접 추가'), findsNothing);
    expect(find.textContaining('산책'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('시트 아래 여백에는 뒤쪽 저장 버튼의 분홍색이 노출되지 않고 닫으면 복원된다', (tester) async {
    await openSheet(tester, 384);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(captureKey),
    );
    final image = await tester.runAsync(() => boundary.toImage());
    final bytes = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final offset = (830 * image!.width + 192) * 4;
    final actual = Color.fromARGB(
      255,
      bytes!.getUint8(offset),
      bytes.getUint8(offset + 1),
      bytes.getUint8(offset + 2),
    );
    // 시트는 바닥에서 24, 뒤쪽 버튼은 16 떨어져 있어 이 위치에 분홍색 띠가 드러났었다.
    expect(
      (actual.r - actual.g).abs(),
      lessThan(0.02),
      reason: '가림막 아래 배경은 분홍 버튼이 아닌 중립색이어야 한다',
    );
    image.dispose();
    await tester.tapAt(const Offset(10, 100));
    await tester.pumpAndSettle();
    expect(find.text('요인 직접 추가'), findsNothing);
    expect(find.text('저장').hitTestable(), findsOneWidget);
    expect(tester.getSize(find.byType(BottomCtaBar)).height, 88);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_theme.dart';
import 'package:reborn_app/features/entries/presentation/widgets/factor_pills.dart';
import 'package:reborn_app/features/settings/presentation/settings_providers.dart';

void main() {
  testWidgets('직접 만든 요인은 고른 아이콘으로, 지운 요인은 ✏️로 보인다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container
        .read(settingsActionsProvider)
        .addCustomFactor('동아리', emoji: '🎵');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: FactorPills(labels: ['공부', '동아리', '지운요인']),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('📚 공부'), findsOneWidget);
    expect(find.text('🎵 동아리'), findsOneWidget);
    expect(find.text('✏️ 지운요인'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/data_revision.dart';
import 'package:reborn_app/app/theme/app_theme.dart';
import 'package:reborn_app/features/entries/data/in_memory_entries_repository.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';
import 'package:reborn_app/features/record/presentation/record_result_screen.dart';
import 'package:reborn_app/shared/widgets/skeleton.dart';

/// 조회를 [failOn]번째 호출부터 [failCount]번 실패시키는 저장소(네트워크가 잠깐 끊긴 상황).
class _FlakyRepository extends InMemoryEntriesRepository {
  _FlakyRepository({required this.failOn});

  final int failOn;
  final int failCount = 1;
  var getCalls = 0;

  @override
  Future<Entry?> get(String id) async {
    getCalls++;
    if (getCalls >= failOn && getCalls < failOn + failCount) {
      throw Exception('network');
    }
    return super.get(id);
  }
}

void main() {
  Future<(ProviderContainer, String)> pumpResult(
    WidgetTester tester,
    _FlakyRepository repo,
  ) async {
    final entry = await repo.create(
      body: '시험이 걱정된다',
      emotion: Emotion.anxiety,
      intensity: 3,
      score: -3,
      createdAt: DateTime(2026, 12, 15, 21),
    );
    final container = ProviderContainer(
      overrides: [entriesRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: RecordResultScreen(entryId: entry.id),
        ),
      ),
    );
    return (container, entry.id);
  }

  testWidgets('저장 직후 첫 프레임(불러오는 중)에는 "찾을 수 없어요"를 보이지 않는다', (tester) async {
    await pumpResult(tester, _FlakyRepository(failOn: 99));

    expect(find.text('기록을 찾을 수 없어요'), findsNothing);
    expect(find.byType(SkeletonPulse), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('시험이 걱정된다'), findsOneWidget);
  });

  testWidgets('코멘트가 도착해 다시 불러올 때 조회가 한 번 실패해도 기록은 그대로 보인다', (tester) async {
    final (container, _) = await pumpResult(
      tester,
      _FlakyRepository(failOn: 2),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('시험이 걱정된다'), findsOneWidget);

    container.read(dataRevisionProvider.notifier).bump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('기록을 찾을 수 없어요'), findsNothing);
    expect(find.text('시험이 걱정된다'), findsOneWidget);
  });

  testWidgets('처음 조회가 실패해도 "찾을 수 없어요" 대신 다시 불러와 보여 준다', (tester) async {
    await pumpResult(tester, _FlakyRepository(failOn: 1));
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('기록을 찾을 수 없어요'), findsNothing);
    expect(find.text('시험이 걱정된다'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/app.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/data_revision.dart';
import 'package:reborn_app/app/main_shell.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/analysis/data/sample_data.dart';
import 'package:reborn_app/features/todos/data/in_memory_todos_repository.dart';
import 'package:reborn_app/shared/widgets/app_bottom_nav_bar.dart';
import '../../helpers/fakes.dart';

final fixedNow = DateTime(2026, 10, 22, 12);

/// 삭제가 늦게 끝나는 저장소(실제 서버처럼). 그동안 화면은 이전 목록을 그대로 보여 준다.
class _SlowDeleteTodos extends InMemoryTodosRepository {
  _SlowDeleteTodos({super.initial});

  @override
  Future<void> delete(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return super.delete(id);
  }
}

/// 체크리스트(F-04)는 기록 탭의 "체크리스트" 칸에 있다.
void main() {
  Future<ProviderContainer> pumpChecklist(
    WidgetTester tester, {
    bool emptyTodos = false,
    bool slowDelete = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(
            FakeNotificationService(),
          ),

          clockProvider.overrideWithValue(() => fixedNow),
          if (emptyTodos)
            todosRepositoryProvider.overrideWithValue(
              InMemoryTodosRepository(),
            ),
          if (slowDelete)
            todosRepositoryProvider.overrideWithValue(
              _SlowDeleteTodos(initial: buildSampleData(fixedNow).todos),
            ),
        ],
        child: const RebornApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNavBar),
        matching: find.text('기록'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('체크리스트'));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MainShell)));
  }

  testWidgets('기록 탭 체크리스트 칸: 항목과 완료율이 보이고 "기록하기" 버튼은 숨는다', (tester) async {
    await pumpChecklist(tester);
    final sample = buildSampleData(fixedNow).todos;

    for (final t in sample) {
      expect(find.text(t.title), findsOneWidget);
    }
    expect(find.text('1/2 완료 · 50%'), findsOneWidget);
    expect(find.text('기록하기'), findsNothing);
  });

  testWidgets('T-15: 항목을 추가하고 체크하면 상태가 저장되고 완료율이 바뀐다', (tester) async {
    final container = await pumpChecklist(tester);

    await tester.enterText(find.byKey(const Key('todo-title')), '하은에게 연락하기');
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();
    expect(find.text('하은에게 연락하기'), findsOneWidget);
    expect(find.text('1/3 완료 · 33%'), findsOneWidget);

    final todos = await container.read(todosRepositoryProvider).list();
    final added = todos.firstWhere((t) => t.title == '하은에게 연락하기');
    await tester.tap(find.byKey(Key('todo-check-${added.id}')));
    await tester.pumpAndSettle();

    final after = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => t.id == added.id);
    expect(after.done, isTrue);
    expect(after.doneAt, fixedNow);
    expect(find.text('2/3 완료 · 67%'), findsOneWidget);
  });

  testWidgets('T-16: 빈 제목은 저장되지 않는다', (tester) async {
    final container = await pumpChecklist(tester);
    final before =
        (await container.read(todosRepositoryProvider).list()).length;

    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();

    expect(find.text('제목을 입력해 주세요.'), findsOneWidget);
    expect(
      (await container.read(todosRepositoryProvider).list()).length,
      before,
    );
  });

  testWidgets('T-17: 항목이 없으면 빈 상태 안내가 나온다', (tester) async {
    await pumpChecklist(tester, emptyTodos: true);
    expect(find.text('체크리스트가 비어 있어요'), findsOneWidget);
    expect(find.text('0/0 완료 · 0%'), findsOneWidget);
  });

  Future<void> swipeOpen(WidgetTester tester, String id) async {
    await tester.drag(find.byKey(Key('todo-$id')), const Offset(-200, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('밀면 수정·삭제 버튼만 드러나고 항목은 지워지지 않는다', (tester) async {
    final container = await pumpChecklist(tester);
    final todo = (await container.read(todosRepositoryProvider).list()).first;
    expect(find.byKey(Key('todo-delete-${todo.id}')), findsNothing);

    await swipeOpen(tester, todo.id);

    expect(find.byKey(Key('todo-edit-${todo.id}')), findsOneWidget);
    expect(find.byKey(Key('todo-delete-${todo.id}')), findsOneWidget);
    expect(await container.read(todosRepositoryProvider).list(), hasLength(2));
  });

  testWidgets('삭제 버튼을 누르고 확인하면 항목이 사라지고, 취소하면 남는다', (tester) async {
    final container = await pumpChecklist(tester);
    final todo = (await container.read(todosRepositoryProvider).list()).first;

    await swipeOpen(tester, todo.id);
    await tester.tap(find.byKey(Key('todo-delete-${todo.id}')));
    await tester.pumpAndSettle();
    expect(find.text('할 일을 삭제할까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(await container.read(todosRepositoryProvider).list(), hasLength(2));

    await swipeOpen(tester, todo.id);
    await tester.tap(find.byKey(Key('todo-delete-${todo.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();

    expect(await container.read(todosRepositoryProvider).list(), hasLength(1));
  });

  testWidgets('일기가 하나도 없어도 체크리스트는 보인다', (tester) async {
    final container = await pumpChecklist(tester);
    await container.read(entriesRepositoryProvider).deleteAll();
    container.read(dataRevisionProvider.notifier).bump();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('todo-title')), findsOneWidget);
    await tester.tap(find.text('달력'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('체크리스트'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('todo-title')), findsOneWidget);
  });

  testWidgets('삭제: 저장이 늦어도 오류 없이 지워진다', (tester) async {
    final container = await pumpChecklist(tester, slowDelete: true);
    final todo = (await container.read(todosRepositoryProvider).list()).first;

    await swipeOpen(tester, todo.id);
    await tester.tap(find.byKey(Key('todo-delete-${todo.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    // 저장을 기다리는 동안 프레임을 계속 그린다.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull, reason: '프레임 $i');
    }

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text(todo.title), findsNothing);
    expect(
      (await container.read(todosRepositoryProvider).list()).map((t) => t.id),
      isNot(contains(todo.id)),
    );
  });

  testWidgets('해야 할 일은 담은 날짜별로 묶이고, 오늘 담은 것은 "오늘" 아래에 온다', (tester) async {
    await pumpChecklist(tester);
    // 샘플: 이틀 전(10월 20일 화요일)에 담은 1개 + 완료 1개.
    expect(find.text('10월 20일 화요일'), findsOneWidget);
    expect(find.text('완료 1'), findsOneWidget);
    expect(find.text('오늘'), findsNothing);

    await tester.enterText(find.byKey(const Key('todo-title')), '산책하기');
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();

    expect(find.text('오늘'), findsOneWidget);
    final today = tester.getTopLeft(find.text('오늘')).dy;
    final added = tester.getTopLeft(find.text('산책하기')).dy;
    final older = tester.getTopLeft(find.text('10월 20일 화요일')).dy;
    expect(today < added && added < older, isTrue, reason: '최근 날짜 묶음이 먼저');
  });

  testWidgets('밀어서 수정을 누르면 제목을 고칠 수 있고, 빈 제목은 저장되지 않는다', (tester) async {
    final container = await pumpChecklist(tester);
    final todo = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => !t.done);

    await swipeOpen(tester, todo.id);
    await tester.tap(find.byKey(Key('todo-edit-${todo.id}')));
    await tester.pumpAndSettle();
    expect(find.text('할 일 고치기'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('todo-edit-field')), '   ');
    await tester.tap(find.byKey(const Key('todo-edit-save')));
    await tester.pumpAndSettle();
    expect(find.text('제목을 입력해 주세요.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('todo-edit-field')),
      '  친구에게 안부 묻기 ',
    );
    await tester.tap(find.byKey(const Key('todo-edit-save')));
    await tester.pumpAndSettle();

    expect(find.text('할 일 고치기'), findsNothing);
    expect(find.text('친구에게 안부 묻기'), findsOneWidget);
    final after = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => t.id == todo.id);
    expect(after.title, '친구에게 안부 묻기');
    expect(after.done, todo.done, reason: '체크 상태는 그대로');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/app.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/data_revision.dart';
import 'package:reborn_app/app/main_shell.dart';
import 'package:reborn_app/app/theme/app_colors.dart';
import 'package:reborn_app/app/theme/app_radii.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/analysis/data/sample_data.dart';
import 'package:reborn_app/features/todos/data/in_memory_todos_repository.dart';
import 'package:reborn_app/features/todos/presentation/todos_providers.dart';
import 'package:reborn_app/shared/widgets/app_bottom_nav_bar.dart';
import 'package:reborn_app/shared/widgets/swipe_action_row.dart';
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
  late FakeNotificationService service;

  Future<ProviderContainer> pumpChecklist(
    WidgetTester tester, {
    bool emptyTodos = false,
    bool slowDelete = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 1400);
    addTearDown(tester.view.reset);
    service = FakeNotificationService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(service),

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

  /// 하단 '추가하기' 버튼을 눌러 키보드 위 입력칸을 연다.
  Future<void> openComposer(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('todo-add-fab')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('todo-title')), findsOneWidget);
  }

  /// 입력칸 바깥(어두운 바탕)을 눌러 닫는다.
  Future<void> closeComposer(WidgetTester tester) async {
    await tester.tapAt(const Offset(200, 120));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('todo-title')), findsNothing);
  }

  testWidgets('기록 탭 체크리스트 칸: 항목과 완료율이 보이고 "기록하기" 버튼은 숨는다', (tester) async {
    await pumpChecklist(tester);
    final sample = buildSampleData(fixedNow).todos;

    for (final t in sample) {
      expect(find.text(t.title), findsOneWidget);
    }
    expect(find.text('1/2 완료'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('기록하기'), findsNothing);
  });

  testWidgets('T-15: 항목을 추가하고 체크하면 상태가 저장되고 완료율이 바뀐다', (tester) async {
    final container = await pumpChecklist(tester);

    await openComposer(tester);
    await tester.enterText(find.byKey(const Key('todo-title')), '하은에게 연락하기');
    await tester.tap(find.byKey(const Key('todo-add')));
    await tester.pumpAndSettle();
    expect(find.text('하은에게 연락하기'), findsOneWidget);
    // 추가해도 입력칸은 비워진 채 남아 이어서 적을 수 있다.
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('todo-title')))
          .controller!
          .text,
      isEmpty,
    );
    await closeComposer(tester);
    expect(find.text('1/3 완료'), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);

    final todos = await container.read(todosRepositoryProvider).list();
    final added = todos.firstWhere((t) => t.title == '하은에게 연락하기');
    await tester.tap(find.byKey(Key('todo-check-${added.id}')));
    await tester.pumpAndSettle();

    final after = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => t.id == added.id);
    expect(after.done, isTrue);
    expect(after.doneAt, fixedNow);
    expect(find.text('2/3 완료'), findsOneWidget);
  });

  testWidgets('T-16: 빈 제목은 저장되지 않는다', (tester) async {
    final container = await pumpChecklist(tester);
    final before =
        (await container.read(todosRepositoryProvider).list()).length;

    await openComposer(tester);
    await tester.tap(find.byKey(const Key('todo-add')));
    await tester.pumpAndSettle();

    expect(find.text('제목을 입력해 주세요.'), findsOneWidget);
    expect(
      (await container.read(todosRepositoryProvider).list()).length,
      before,
    );
  });

  testWidgets('빈 칸에서 키보드 완료를 누르면 오류 없이 입력칸과 키보드가 닫힌다', (tester) async {
    await pumpChecklist(tester);
    await openComposer(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('제목을 입력해 주세요.'), findsNothing);
    expect(find.byKey(const Key('todo-title')), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('화면 키보드가 내려가도(하드웨어 키보드 등) 입력칸은 열려 있어 이어서 추가할 수 있다', (
    tester,
  ) async {
    final container = await pumpChecklist(tester);
    await openComposer(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('todo-title')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('todo-title')), '걷기');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final todos = await container.read(todosRepositoryProvider).list();
    expect(todos.any((t) => t.title == '걷기'), isTrue);
  });

  testWidgets('입력칸을 눌러 키보드가 올라와도 하단 탭 바는 따라 올라오지 않는다', (tester) async {
    await pumpChecklist(tester);
    final before = tester.getRect(find.byType(AppBottomNavBar));
    final fabBefore = tester.getRect(find.byKey(const Key('todo-add-fab')));
    await openComposer(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    final navs = find.byType(AppBottomNavBar);
    if (navs.evaluate().isNotEmpty) {
      expect(
        tester.getRect(navs).top,
        greaterThanOrEqualTo(before.top),
        reason: '키보드 위로 떠오르지 않는다',
      );
    }
    expect(
      tester.getRect(find.byKey(const Key('todo-add-fab'))).top,
      fabBefore.top,
      reason: '뒤의 추가하기 버튼도 키보드를 따라 올라오지 않는다',
    );
    // 입력칸은 키보드 바로 위에 붙어 뜬다.
    final field = tester.getRect(find.byKey(const Key('todo-title')));
    expect(field.bottom, lessThanOrEqualTo(1400 - 336));
    expect(field.bottom, greaterThan(1400 - 336 - 40), reason: '키보드 바로 위');
  });

  testWidgets('체크리스트 할 일 행은 완전히 둥근 알약, 진행 카드는 일반 카드 모서리다', (tester) async {
    final container = await pumpChecklist(tester);
    final todo = (await container.read(todosRepositoryProvider).list()).first;
    expect(
      tester
          .widget<SwipeActionRow>(find.byKey(Key('todo-${todo.id}')))
          .borderRadius,
      AppRadii.pillBorderRadius,
    );
    final progress = tester.widget<Container>(
      find.byKey(const Key('checklist-progress')),
    );
    expect(
      (progress.decoration! as BoxDecoration).borderRadius,
      AppRadii.cardBorderRadius,
      reason: '진행 카드는 일반 카드 모서리(완전 둥글게 하지 않음)',
    );
  });

  testWidgets('T-17: 항목이 없으면 빈 상태 안내가 나온다', (tester) async {
    await pumpChecklist(tester, emptyTodos: true);
    expect(find.text('체크리스트가 비어 있어요'), findsOneWidget);
    expect(find.text('0/0 완료'), findsOneWidget);
  });

  testWidgets('진행률: 큰 "x/y 완료" 아래 핑크 막대가 완료 비율만큼 찬다', (tester) async {
    await pumpChecklist(tester);
    final count = find.byKey(const Key('checklist-count'));
    expect(tester.widget<Text>(count).data, '1/2 완료');
    final fill = find.byKey(const Key('checklist-bar-fill'));
    final bar = find.byKey(const Key('checklist-bar'));
    final colors = AppColors.light;
    expect((tester.widget<ColoredBox>(fill)).color, colors.cta);
    expect(
      tester.getSize(fill).width,
      closeTo(tester.getSize(bar).width / 2, 1),
    );
    expect(
      tester.getTopLeft(bar).dy,
      greaterThan(tester.getBottomLeft(count).dy),
      reason: '숫자가 막대 위에 있다',
    );
  });

  testWidgets('체크리스트에는 입력칸 대신 하단 "추가하기" 버튼이 있고, 누르면 알약 입력칸이 열려 바로 적을 수 있다', (
    tester,
  ) async {
    await pumpChecklist(tester);
    expect(find.byKey(const Key('todo-title')), findsNothing);
    expect(find.text('추가하기'), findsOneWidget);
    final fab = tester.getRect(find.byKey(const Key('todo-add-fab')));
    final nav = tester.getRect(find.byType(AppBottomNavBar));
    expect(fab.bottom, lessThan(nav.top), reason: '탭 바 위에 떠 있다');

    await openComposer(tester);
    expect(tester.testTextInput.isVisible, isTrue, reason: '열자마자 키보드가 올라온다');
    final input = tester.widget<TextField>(find.byKey(const Key('todo-title')));
    expect(
      (input.decoration!.enabledBorder! as OutlineInputBorder).borderRadius,
      AppRadii.pillBorderRadius,
    );
    final field = find.byKey(const Key('todo-title'));
    final add = find.byKey(const Key('todo-add'));
    final fieldBox = tester.getRect(field);
    final addBox = tester.getRect(add);
    expect(fieldBox.contains(addBox.center), isTrue, reason: '버튼이 입력칸 안에 있다');
    expect(find.bySemanticsLabel('추가'), findsOneWidget);
  });

  testWidgets('시계 버튼으로 시각을 고르면 칩이 보이고, 추가하면 시각순으로 놓이고 그 시각에 알림이 예약된다', (
    tester,
  ) async {
    final container = await pumpChecklist(tester);

    // 시각 없이 하나 먼저 추가.
    await openComposer(tester);
    await tester.enterText(find.byKey(const Key('todo-title')), '물 마시기');
    await tester.tap(find.byKey(const Key('todo-add')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('todo-title')), '산책하기');
    await tester.tap(find.byKey(const Key('todo-time')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('time-picker-wheel')), findsOneWidget);
    // 기본값은 다음 정각(지금 낮 12시 → 오후 1시).
    await tester.tap(find.byKey(const Key('time-picker-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('todo-time-chip')), findsOneWidget);
    expect(find.text('오늘 오후 1시'), findsOneWidget);

    await tester.tap(find.byKey(const Key('todo-add')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('todo-time-chip')),
      findsNothing,
      reason: '추가하면 칩은 비워진다',
    );

    final todos = await container.read(todosRepositoryProvider).list();
    final walk = todos.firstWhere((t) => t.title == '산책하기');
    expect(walk.remindAt, DateTime(2026, 10, 22, 13));
    expect(service.todoReminders[walk.id], (
      title: '산책하기',
      at: DateTime(2026, 10, 22, 13),
    ));
    expect(service.permissionRequests, 1, reason: '시각을 고를 때 알림 권한을 묻는다');

    // 행에 시각이 보이고, 시각 있는 할 일이 위로 온다.
    final walkRow = find.byKey(Key('todo-${walk.id}'));
    expect(
      find.descendant(of: walkRow, matching: find.text('오후 1시')),
      findsOneWidget,
    );
    final water = todos.firstWhere((t) => t.title == '물 마시기');
    expect(
      tester.getTopLeft(walkRow).dy,
      lessThan(tester.getTopLeft(find.byKey(Key('todo-${water.id}'))).dy),
    );

    // 체크하면 알림이 취소되고, 풀면 다시 예약된다.
    await closeComposer(tester);
    await tester.tap(find.byKey(Key('todo-check-${walk.id}')));
    await tester.pumpAndSettle();
    expect(service.todoReminders.containsKey(walk.id), isFalse);
    await tester.tap(find.byKey(Key('todo-check-${walk.id}')));
    await tester.pumpAndSettle();
    expect(service.todoReminders.containsKey(walk.id), isTrue);
  });

  testWidgets('고른 시각은 칩의 ×로 지울 수 있다', (tester) async {
    await pumpChecklist(tester);
    await openComposer(tester);
    await tester.tap(find.byKey(const Key('todo-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('time-picker-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('todo-time-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('todo-time-chip')), findsNothing);
  });

  testWidgets('알림 설정에서 체크리스트 알림을 끄면 시각은 보이지만 예약은 하지 않는다', (tester) async {
    final container = await pumpChecklist(tester);
    final settings = await container.read(settingsRepositoryProvider).get();
    await container
        .read(settingsRepositoryProvider)
        .save(
          settings.copyWith(
            notifications: settings.notifications.copyWith(todoReminder: false),
          ),
        );
    await openComposer(tester);
    await tester.enterText(find.byKey(const Key('todo-title')), '산책하기');
    await tester.tap(find.byKey(const Key('todo-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('time-picker-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('todo-add')));
    await tester.pumpAndSettle();
    expect(find.text('오후 1시'), findsOneWidget);
    expect(service.todoReminders, isEmpty);
  });

  testWidgets('할 일을 지우면 예약된 알림도 취소된다', (tester) async {
    final container = await pumpChecklist(tester);
    final actions = container.read(todoActionsProvider);
    await service.requestPermission();
    final todo = await actions.add(
      title: '병원 가기',
      now: fixedNow,
      remindAt: DateTime(2026, 10, 22, 15),
    );
    expect(service.todoReminders.containsKey(todo.id), isTrue);
    await actions.delete(todo.id);
    expect(service.todoReminders.containsKey(todo.id), isFalse);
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
    expect(find.byKey(const Key('todo-add-fab')), findsOneWidget);
    await tester.tap(find.text('달력'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('체크리스트'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('todo-add-fab')), findsOneWidget);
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

    await openComposer(tester);
    await tester.enterText(find.byKey(const Key('todo-title')), '산책하기');
    await tester.tap(find.byKey(const Key('todo-add')));
    await tester.pumpAndSettle();

    expect(find.text('오늘'), findsOneWidget);
    final today = tester.getTopLeft(find.text('오늘')).dy;
    final added = tester.getTopLeft(find.text('산책하기')).dy;
    final older = tester.getTopLeft(find.text('10월 20일 화요일')).dy;
    expect(today < added && added < older, isTrue, reason: '최근 날짜 묶음이 먼저');
  });

  testWidgets('지난 시각을 고르면 내일로 잡혀 "내일" 묶음 맨 위에 온다', (tester) async {
    final container = await pumpChecklist(tester);
    await openComposer(tester);
    await tester.enterText(find.byKey(const Key('todo-title')), '아침 스트레칭');
    await tester.tap(find.byKey(const Key('todo-time')));
    await tester.pumpAndSettle();
    // 오후 1시 → 오전 1시(지난 시각)로 바꾼다.
    await tester.drag(find.text('오후').last, const Offset(0, 40));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('time-picker-save')));
    await tester.pumpAndSettle();
    expect(find.text('내일 오전 1시'), findsOneWidget);
    await tester.tap(find.byKey(const Key('todo-add')));
    await tester.pumpAndSettle();

    final todo = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => t.title == '아침 스트레칭');
    expect(todo.remindAt, DateTime(2026, 10, 23, 1));
    expect(find.text('내일'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('내일')).dy,
      lessThan(tester.getTopLeft(find.text('10월 20일 화요일')).dy),
    );
  });

  testWidgets('고치기 시트에서 시각을 정하면 저장되고 알림이 예약된다', (tester) async {
    final container = await pumpChecklist(tester);
    await service.requestPermission();
    final todo = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => !t.done);
    await swipeOpen(tester, todo.id);
    await tester.tap(find.byKey(Key('todo-edit-${todo.id}')));
    await tester.pumpAndSettle();
    expect(find.text('시간 정하기'), findsOneWidget);
    await tester.tap(find.byKey(const Key('todo-edit-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('time-picker-save')));
    await tester.pumpAndSettle();
    expect(find.text('오늘 오후 1시'), findsOneWidget);
    await tester.tap(find.byKey(const Key('todo-edit-save')));
    await tester.pumpAndSettle();

    final after = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => t.id == todo.id);
    expect(after.remindAt, DateTime(2026, 10, 22, 13));
    expect(after.title, todo.title);
    expect(service.todoReminders[todo.id]?.at, DateTime(2026, 10, 22, 13));
  });

  testWidgets('권한을 아직 안 받았어도 고치기 시트에서 시각을 정하면 권한을 받은 뒤 알림이 예약된다', (
    tester,
  ) async {
    final container = await pumpChecklist(tester);
    expect(service.permissionRequests, 0);
    final todo = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => !t.done);
    await swipeOpen(tester, todo.id);
    await tester.tap(find.byKey(Key('todo-edit-${todo.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('todo-edit-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('time-picker-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('todo-edit-save')));
    await tester.pumpAndSettle();

    expect(service.permissionRequests, 1);
    expect(service.todoReminders[todo.id]?.at, DateTime(2026, 10, 22, 13));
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

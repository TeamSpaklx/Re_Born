import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_colors.dart';
import 'package:reborn_app/shared/widgets/segmented_control.dart';
import 'package:go_router/go_router.dart';
import 'package:reborn_app/app/app.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/main_shell.dart';
import 'package:reborn_app/app/router.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/ai_comment/data/fake_ai_comment_service.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/presentation/widgets/entry_card.dart';
import 'package:reborn_app/features/record/presentation/record_form_screen.dart';
import 'package:reborn_app/features/record/presentation/record_result_screen.dart';
import 'package:reborn_app/features/settings/presentation/settings_providers.dart';
import 'package:reborn_app/features/todos/models/todo.dart';
import 'package:reborn_app/shared/widgets/app_card.dart';
import 'package:reborn_app/shared/widgets/choice_chip_button.dart';
import 'package:reborn_app/shared/widgets/cta_button.dart';
import 'package:reborn_app/shared/widgets/page_scaffold.dart';
import 'package:reborn_app/shared/widgets/swipe_action_row.dart';
import '../../helpers/fakes.dart';

final fixedNow = DateTime(2026, 10, 22, 12);

/// 작성 화면 전체를 감싸는 스크롤(맨 바깥 Scrollable).
Finder formScrollable() => find
    .descendant(
      of: find.byType(RecordFormScreen),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  void useDesignScreen(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);
  }

  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    useDesignScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(
            FakeNotificationService(),
          ),
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: const RebornApp(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MainShell)));
  }

  testWidgets('세그먼트를 달력→목록→체크리스트로 바꿔도 선택 알약이 끊기지 않고 미끄러진다', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    final segment = find.byType(SegmentedControl);
    Rect pill() => tester.getRect(
      find.descendant(of: segment, matching: find.byType(AnimatedPositioned)),
    );
    var from = pill();
    for (final label in ['목록', '체크리스트', '달력']) {
      await tester.tap(
        find.descendant(of: segment, matching: find.text(label)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final mid = pill();
      await tester.pumpAndSettle();
      final to = pill();
      expect(
        (mid.left - from.left).abs() > 1 && (mid.left - to.left).abs() > 1,
        isTrue,
        reason:
            '$label: 중간 프레임에 알약이 시작·끝 사이에 있어야 한다 '
            '(from ${from.left}, mid ${mid.left}, to ${to.left})',
      );
      from = to;
    }
  });

  Future<void> openRecordForm(WidgetTester tester) async {
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기록하기'));
    await tester.pumpAndSettle();
  }

  Future<void> pickEmotionAndIntensity(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('emotion-sadness')));
    await tester.tap(find.byKey(const Key('emotion-sadness')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('intensity-2')));
    await tester.tap(find.byKey(const Key('intensity-2')));
    await tester.pump();
  }

  Future<void> tapNext(WidgetTester tester) async {
    await tester.pump();
    await tester.tap(find.byKey(const Key('record-next')));
    await tester.pumpAndSettle();
  }

  Future<void> pickFactors(WidgetTester tester, List<String> labels) async {
    for (final label in labels) {
      await tester.ensureVisible(find.byKey(Key('factor-$label')));
      await tester.tap(find.byKey(Key('factor-$label')));
      await tester.pump();
    }
  }

  /// 새 기록 세 단계: ① 슬픔·강도 2 → ② 요인 → ③ 본문(저장 버튼은 누르지 않는다).
  Future<void> fillNewRecord(
    WidgetTester tester,
    String body, {
    List<String> factors = const ['공부'],
  }) async {
    await pickEmotionAndIntensity(tester);
    await tapNext(tester);
    await pickFactors(tester, factors);
    await tapNext(tester);
    await tester.enterText(find.byKey(const Key('record-body')), body);
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.pump(); // 방금 입력한 내용으로 저장 버튼이 켜지도록 한 프레임 그린다
    await tester.scrollUntilVisible(
      find.text('저장'),
      100,
      scrollable: formScrollable(),
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
  }

  testWidgets('기록 탭: 달력에서 날짜를 고르면 그날의 기록이 보인다', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();

    expect(find.text('기록하기'), findsOneWidget);
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(find.text('오늘은 아직 기록이 없어요.'), findsOneWidget);
    expect(find.text('10월의 마음'), findsOneWidget);

    await tester.tap(find.byKey(const Key('day-2026-10-21')));
    await tester.pumpAndSettle();
    expect(find.text('10월 21일 수요일'), findsOneWidget);
    expect(find.text('과제가 많아 지쳤다. 아무것도 하기 싫었다.'), findsWidgets);
  });

  testWidgets('기록 탭 달력: 고른 날의 기록 카드 아래에 그날 체크리스트가 보이고 체크할 수 있다', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    final todos = await container.read(todosRepositoryProvider).list();
    final open = todos.firstWhere((t) => !t.done); // 10월 20일에 담음
    final done = todos.firstWhere((t) => t.done); // 10월 19일에 담음
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();

    // 그날 할 일이 없으면 칸도 없다.
    await tester.tap(find.byKey(const Key('day-2026-10-21')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('day-todos')), findsNothing);

    await tester.tap(find.byKey(const Key('day-2026-10-20')));
    await tester.pumpAndSettle();
    final card = find.byKey(const Key('day-todos'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text(open.title)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text(done.title)),
      findsNothing,
    );
    expect(
      find.descendant(of: card, matching: find.text('0/1 완료')),
      findsOneWidget,
    );
    final entryCard = find.byType(EntryCard).last;
    expect(
      tester.getTopLeft(card).dy,
      greaterThan(tester.getBottomLeft(entryCard).dy),
    );

    await tester.tap(
      find.descendant(of: card, matching: find.text(open.title)),
    );
    await tester.pumpAndSettle();
    final after = (await container.read(todosRepositoryProvider).list())
        .firstWhere((t) => t.id == open.id);
    expect(after.done, isTrue);
    expect(
      find.descendant(of: card, matching: find.text('1/1 완료')),
      findsOneWidget,
    );

    // 고정된 제목 아래로 가려지지 않게 화면 가운데로 올린다.
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const Key('day-2026-10-19'))),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('day-2026-10-19')));
    await tester.pumpAndSettle();
    expect(find.text('10월 19일 월요일'), findsOneWidget);
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text(done.title)),
      findsOneWidget,
    );
  });

  testWidgets('기록 탭: 목록으로 바꾸면 날짜별로 묶여 보인다', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();

    expect(find.text('10월 21일 수요일'), findsOneWidget);
    expect(find.text('과제가 많아 지쳤다. 아무것도 하기 싫었다.'), findsWidgets);
  });

  testWidgets('목록: 그 달 일기만 보이고, 이전 달로 가면 그 달 일기가 보인다', (tester) async {
    final container = await pumpApp(tester);
    final all = await container.read(entriesRepositoryProvider).list();
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();

    final october = all
        .where((e) => e.createdAt.year == 2026 && e.createdAt.month == 10)
        .length;
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(find.text('전체 $october'), findsOneWidget);
    expect(find.text('9월 30일 수요일'), findsNothing, reason: '9월 일기는 안 보인다');

    await tester.tap(find.bySemanticsLabel('이전 달'));
    await tester.pumpAndSettle();
    final september = all
        .where((e) => e.createdAt.year == 2026 && e.createdAt.month == 9)
        .length;
    expect(find.text('2026년 9월'), findsOneWidget);
    expect(find.text('전체 $september'), findsOneWidget);
    expect(find.text('9월 30일 수요일'), findsOneWidget);

    // 달력과 같은 달을 본다.
    await tester.tap(find.text('달력'));
    await tester.pumpAndSettle();
    expect(find.text('2026년 9월'), findsOneWidget);

    // "오늘"을 누르면 이번 달로 돌아온다.
    await tester.tap(find.byKey(const Key('month-today')));
    await tester.pumpAndSettle();
    expect(find.text('2026년 10월'), findsOneWidget);
  });

  testWidgets('목록: 스크롤해도 달 머리줄과 감정 칩은 제목 아래에 붙어 있다', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();

    final titleBefore = tester
        .getTopLeft(find.byKey(const Key('month-title')))
        .dy;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pumpAndSettle();

    final title = find.byKey(const Key('month-title'));
    final chips = find.byKey(const Key('emotion-filter'));
    expect(title, findsOneWidget);
    expect(chips, findsOneWidget);
    final titleAfter = tester.getTopLeft(title).dy;
    expect(titleAfter, lessThan(titleBefore), reason: '세그먼트가 지나가며 위로 붙는다');
    expect(titleAfter, greaterThan(0), reason: '화면 밖으로 나가지 않는다');
    // 더 내려도 같은 자리.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title).dy, titleAfter);
  });

  testWidgets('목록: 감정 칩을 누르면 그 감정 일기만 보이고 "전체"로 돌아온다', (tester) async {
    final container = await pumpApp(tester);
    final october = (await container.read(entriesRepositoryProvider).list())
        .where((e) => e.createdAt.year == 2026 && e.createdAt.month == 10)
        .toList();
    final sadness = october.where((e) => e.emotion == Emotion.sadness).toList();
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('emotion-filter-sadness')));
    await tester.pumpAndSettle();
    expect(find.byType(EntryCard), findsNWidgets(sadness.length));

    await tester.tap(find.byKey(const Key('emotion-filter-all')));
    await tester.pumpAndSettle();
    expect(
      find.byType(EntryCard, skipOffstage: false),
      findsNWidgets(october.length),
    );
  });

  testWidgets('목록: 고른 감정 칩은 핑크가 아니라 회색이다', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();

    Color fillOf(String key) {
      final box = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(Key(key)),
              matching: find.byType(Container),
            )
            .first,
      );
      return (box.decoration! as BoxDecoration).color!;
    }

    expect(fillOf('emotion-filter-all'), AppColors.light.ctaSecondary);
    await tester.tap(find.byKey(const Key('emotion-filter-sadness')));
    await tester.pumpAndSettle();
    expect(fillOf('emotion-filter-sadness'), AppColors.light.ctaSecondary);
    expect(fillOf('emotion-filter-all'), AppColors.light.cardWhite);
  });

  /// 기록 탭 달력에서 10월 21일을 고르고 그날 카드까지 내려 첫 카드를 왼쪽으로 민다.
  Future<void> openFirstCardActions(WidgetTester tester) async {
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('day-2026-10-21')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(SwipeActionRow).first, const Offset(-200, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('기록 탭: 카드를 밀면 수정·삭제 버튼이 나오고, 삭제는 확인 팝업 뒤에 지운다', (tester) async {
    final container = await pumpApp(tester);
    final entries = container.read(entriesRepositoryProvider);
    final before = (await entries.list()).length;

    await openFirstCardActions(tester);
    expect(find.text('기록을 삭제할까요?'), findsNothing, reason: '밀기만으로는 묻지 않는다');
    expect((await entries.list()).length, before);

    await tester.tap(
      find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('entry-delete-'),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('기록을 삭제할까요?'), findsOneWidget);
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();

    expect((await entries.list()).length, before - 1);
  });

  testWidgets('기록 탭: 카드를 밀어 수정을 누르면 수정 화면이 열린다', (tester) async {
    await pumpApp(tester);
    await openFirstCardActions(tester);

    await tester.tap(
      find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('entry-edit-'),
          )
          .first,
    );
    await tester.pumpAndSettle();

    expect(find.byType(RecordFormScreen), findsOneWidget);
  });

  /// 하단 저장 버튼(비활성이면 onPressed가 null).
  CtaButton saveButton(WidgetTester tester) => tester.widget<CtaButton>(
    find.descendant(
      of: find.byKey(const Key('record-save')),
      matching: find.byType(CtaButton),
    ),
  );

  testWidgets('T-11: 공백만 입력하면 저장 버튼이 꺼져 있고 무엇이 남았는지 알려 준다', (tester) async {
    final container = await pumpApp(tester);
    final before =
        (await container.read(entriesRepositoryProvider).list()).length;
    await openRecordForm(tester);
    await fillNewRecord(tester, '   ');
    await tester.pump();

    expect(saveButton(tester).onPressed, isNull);
    expect(find.text('내용을 채워 주세요'), findsOneWidget);
    expect(
      (await container.read(entriesRepositoryProvider).list()).length,
      before,
    );
  });

  CtaButton nextButton(WidgetTester tester) => tester.widget<CtaButton>(
    find.descendant(
      of: find.byKey(const Key('record-next')),
      matching: find.byType(CtaButton),
    ),
  );

  testWidgets('T-12: 감정·강도를 고르지 않으면 다음으로 갈 수 없고, 요인 없이는 2단계에 머문다', (
    tester,
  ) async {
    await pumpApp(tester);
    await openRecordForm(tester);

    expect(find.text('지금 어떤 마음인가요?'), findsOneWidget);
    expect(nextButton(tester).onPressed, isNull);
    expect(find.text('감정·강도를 골라 주세요'), findsOneWidget);

    await pickEmotionAndIntensity(tester);
    expect(nextButton(tester).onPressed, isNotNull);
    await tester.pumpAndSettle(); // 안내 문구가 페이드로 사라질 때까지
    expect(find.byKey(const Key('record-save-hint')), findsNothing);

    await tapNext(tester);
    expect(find.text('무엇 때문이었나요?'), findsOneWidget);
    expect(nextButton(tester).onPressed, isNull);
    expect(find.text('요인을 하나 이상 골라 주세요'), findsOneWidget);
  });

  testWidgets('강도: 한 줄 다섯 칸, 고른 단계의 기준이 아래에 보이고 기준표를 열 수 있다', (tester) async {
    await pumpApp(tester);
    await openRecordForm(tester);
    await tester.ensureVisible(find.byKey(const Key('intensity-3')));
    await tester.tap(find.byKey(const Key('intensity-3')));
    await tester.pump();
    expect(find.text('집중력이나 행동에 영향을 줌'), findsOneWidget);

    await tester.tap(find.byKey(const Key('intensity-table')));
    await tester.pumpAndSettle();
    expect(find.text('감정 강도 기준표'), findsOneWidget);
    expect(find.text('5 압도됨'), findsOneWidget);
  });

  testWidgets('T-10: 본문·슬픔·강도 2로 저장하면 목록에 생기고 점수는 −2', (tester) async {
    final container = await pumpApp(tester);
    await openRecordForm(tester);

    await fillNewRecord(tester, '하은이가 노트를 돌려줄 때 고맙다는 말이 없어 서운했다');
    await tapSave(tester);

    final saved =
        (await container.read(entriesRepositoryProvider).list()).first;
    expect(saved.body, contains('하은이가'));
    expect(saved.emotion, Emotion.sadness);
    expect(saved.score, -2);

    // 저장하면 결과 화면으로 가고, AI 코멘트가 도착한다.
    expect(find.byType(RecordResultScreen), findsOneWidget);
    // 저장 완료 체크 애니메이션이 한 번 나오고, 낭독기에는 저장했다고 알린다.
    expect(find.byKey(const Key('record-success')), findsOneWidget);
    expect(find.bySemanticsLabel('오늘의 마음을 저장했어요'), findsOneWidget);
    expect(find.byType(RecordFormScreen), findsNothing);
    expect(find.text('강도 2단계 · 의식됨'), findsOneWidget);
    expect(find.byKey(const Key('ai-comment')), findsOneWidget);
    final stored = await container
        .read(entriesRepositoryProvider)
        .get(saved.id);
    expect(stored!.feedback, isNotNull);

    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordResultScreen), findsNothing);
    expect(find.textContaining('하은이가 노트를'), findsOneWidget);
  });

  testWidgets('결과 화면: 고른 영향 요인과 쓴 일기가 감정 카드 아래에 보인다', (tester) async {
    await pumpApp(tester);
    await openRecordForm(tester);
    await fillNewRecord(tester, '과제가 많아 지쳤다', factors: const ['공부', '학교']);
    await tapSave(tester);

    final factors = find.byKey(const Key('result-factors'));
    expect(factors, findsOneWidget);
    expect(
      find.descendant(of: factors, matching: find.textContaining('공부')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: factors, matching: find.textContaining('학교')),
      findsOneWidget,
    );
    final diary = find.byKey(const Key('result-diary'));
    expect(diary, findsOneWidget);
    expect(
      find.descendant(of: diary, matching: find.text('과제가 많아 지쳤다')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: diary, matching: find.text('일기')),
      findsOneWidget,
    );
    // 감정 카드 → 요인 → 일기 → AI 코멘트 순서.
    final emotionBottom = tester
        .getBottomLeft(find.byKey(const Key('result-level')))
        .dy;
    expect(tester.getTopLeft(factors).dy, greaterThan(emotionBottom));
    expect(
      tester.getTopLeft(diary).dy,
      greaterThan(tester.getBottomLeft(factors).dy),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('ai-comment'))).dy,
      greaterThan(tester.getBottomLeft(diary).dy),
    );
  });

  testWidgets('상세 화면: 일기는 제목이 붙은 카드 프레임 안에 보인다', (tester) async {
    final container = await pumpApp(tester);
    final entry =
        (await container.read(entriesRepositoryProvider).list()).first;
    GoRouter.of(
      tester.element(find.byType(MainShell)),
    ).push(AppRoutes.recordDetail(entry.id));
    await tester.pumpAndSettle();

    final diary = find.byKey(const Key('detail-diary'));
    expect(diary, findsOneWidget);
    expect(
      find.descendant(of: diary, matching: find.text(entry.body)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: diary, matching: find.text('일기')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: diary, matching: find.byType(AppCard)),
      findsOneWidget,
    );
  });

  testWidgets('결과 화면: AI 제안을 담으면 행에는 되돌리기 버튼만 보인다', (tester) async {
    final container = await pumpApp(tester);
    await openRecordForm(tester);
    await fillNewRecord(tester, '과제가 많아 지쳤다');
    await tapSave(tester);

    final firstSuggestion = find.byKey(const Key('ai-suggestion-0'));
    expect(firstSuggestion, findsOneWidget);
    await tester.tap(
      find.descendant(of: firstSuggestion, matching: find.text('체크리스트에 담기')),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: firstSuggestion, matching: find.text('되돌리기')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstSuggestion, matching: find.text('담았어요')),
      findsNothing,
    );
    final todos = await container.read(todosRepositoryProvider).list();
    final saved =
        (await container.read(entriesRepositoryProvider).list()).first;
    final added = todos.firstWhere((t) => t.entryId == saved.id);
    expect(added.source, TodoSource.suggestion);
  });

  testWidgets('결과 화면: 제안을 담은 뒤 토스트의 "되돌리기"를 누르면 체크리스트에서 빠진다', (tester) async {
    final container = await pumpApp(tester);
    await openRecordForm(tester);
    await fillNewRecord(tester, '과제가 많아 지쳤다');
    await tapSave(tester);
    final before =
        (await container.read(todosRepositoryProvider).list()).length;

    final firstSuggestion = find.byKey(const Key('ai-suggestion-0'));
    await tester.tap(
      find.descendant(of: firstSuggestion, matching: find.text('체크리스트에 담기')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      (await container.read(todosRepositoryProvider).list()).length,
      before + 1,
    );
    expect(
      find.descendant(of: firstSuggestion, matching: find.text('되돌리기')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('toast-action')), findsOneWidget);

    await tester.tap(find.byKey(const Key('toast-action')));
    await tester.pumpAndSettle();

    expect(
      (await container.read(todosRepositoryProvider).list()).length,
      before,
    );
    expect(
      find.descendant(of: firstSuggestion, matching: find.text('체크리스트에 담기')),
      findsOneWidget,
    );
  });

  testWidgets('AI 제안: 토스트가 사라져도 행에서 되돌리고 다시 담을 수 있다', (tester) async {
    final container = await pumpApp(tester);
    await openRecordForm(tester);
    await fillNewRecord(tester, '과제가 많아 지쳤다');
    await tapSave(tester);
    final before = await container.read(todosRepositoryProvider).list();
    final row = find.byKey(const Key('ai-suggestion-0'));
    Finder action(String label) =>
        find.descendant(of: row, matching: find.text(label));
    await tester.tap(action('체크리스트에 담기'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('toast-action')), findsNothing);
    expect(action('되돌리기'), findsOneWidget);
    expect(action('담았어요'), findsNothing);
    await tester.tap(action('되돌리기'));
    await tester.pumpAndSettle();
    expect(action('체크리스트에 담기'), findsOneWidget);
    expect(
      (await container.read(todosRepositoryProvider).list()).map((t) => t.id),
      before.map((t) => t.id),
      reason: '기존 체크리스트 항목은 그대로 유지한다',
    );
    await tester.tap(action('체크리스트에 담기'));
    await tester.pumpAndSettle();
    expect(action('되돌리기'), findsOneWidget);
    expect(
      (await container.read(todosRepositoryProvider).list()).length,
      before.length + 1,
    );
  });

  testWidgets('목록: 일기가 없는 달이면 "일기 쓰기"만 있고 떠 있는 "기록하기"는 숨는다', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();
    expect(find.text('기록하기'), findsOneWidget);

    // 샘플 일기는 약 1년 전(2025년 10월 말)부터라 2025년 9월은 비어 있다.
    for (var i = 0; i < 13; i++) {
      await tester.tap(find.bySemanticsLabel('이전 달'));
      await tester.pumpAndSettle();
    }
    expect(find.text('2025년 9월'), findsOneWidget);
    expect(find.text('이 달에 쓴 일기가 없어요'), findsOneWidget);
    expect(find.text('일기 쓰기'), findsOneWidget);
    expect(find.text('기록하기'), findsNothing);
  });

  group('언제 · 영향 요인', () {
    testWidgets('어제 밤으로 바꿔 저장하면 그 시각·요인으로 저장된다', (tester) async {
      final container = await pumpApp(tester);
      await openRecordForm(tester);
      expect(find.text('오늘 · 점심 12:00'), findsOneWidget);

      // 휠에서 하루 전(어제)으로 옮기고 확인.
      await tester.tap(find.byKey(const Key('recorded-at')));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const Key('date-time-picker-day')),
        const Offset(0, 40),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('date-time-picker-save')));
      await tester.pumpAndSettle();
      expect(find.text('어제 · 점심 12:00'), findsOneWidget);

      // 어제라서 밤 칩도 고를 수 있다(대표 시각 10:30).
      await tester.tap(find.byKey(const Key('day-part-night')));
      await tester.pump();
      expect(find.text('어제 · 밤 10:30'), findsOneWidget);

      await fillNewRecord(tester, '늦게까지 공부했다', factors: ['공부', '잠']);
      expect(find.text('어제 · 밤 10:30'), findsOneWidget, reason: '3단계에도 언제 줄');
      await tapSave(tester);

      final saved = (await container.read(entriesRepositoryProvider).list())
          .firstWhere((e) => e.body == '늦게까지 공부했다');
      expect(saved.createdAt, DateTime(2026, 10, 21, 22, 30));
      expect(saved.factors, ['공부', '잠']);
    });

    testWidgets('오늘이면 아직 안 온 시간대 칩은 꺼져 있다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      // 지금은 12:00(점심). 저녁·밤은 아직이다.
      await tester.tap(find.byKey(const Key('day-part-night')));
      await tester.pump();
      expect(find.text('오늘 · 점심 12:00'), findsOneWidget);
      await tester.tap(find.byKey(const Key('day-part-morning')));
      await tester.pump();
      expect(find.text('오늘 · 아침 8:00'), findsOneWidget);
    });

    testWidgets('요인을 직접 추가하면 칩이 생기고 바로 골라진다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      await pickEmotionAndIntensity(tester);
      await tapNext(tester);
      await tester.ensureVisible(find.byKey(const Key('factor-add')));
      await tester.tap(find.byKey(const Key('factor-add')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('factor-add-field')), '공부');
      await tester.tap(find.byKey(const Key('factor-add-save')));
      await tester.pump();
      expect(find.text('이미 있는 요인이에요.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('factor-add-field')), '동아리');
      await tester.tap(find.byKey(const Key('factor-add-save')));
      await tester.pumpAndSettle();

      final chip = find.byKey(const Key('factor-동아리'));
      expect(chip, findsOneWidget);
      expect(tester.getSemantics(chip), containsSemantics(isSelected: true));
    });

    /// 2단계에서 "＋ 직접 추가" 시트를 연다.
    Future<void> openAddFactorSheet(WidgetTester tester) async {
      await pickEmotionAndIntensity(tester);
      await tapNext(tester);
      await tester.ensureVisible(find.byKey(const Key('factor-add')));
      await tester.tap(find.byKey(const Key('factor-add')));
      await tester.pumpAndSettle();
    }

    Future<void> tapInSheet(WidgetTester tester, Key key) async {
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
    }

    testWidgets('아이콘 격자는 접혀 있다가 아이콘 버튼을 누르면 펼쳐지고, 고르면 접힌다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      await openAddFactorSheet(tester);
      expect(find.byKey(const Key('factor-icon-🎵')), findsNothing);

      await tapInSheet(tester, const Key('factor-icon-preview'));
      expect(find.byKey(const Key('factor-icon-🎵')), findsOneWidget);

      await tapInSheet(tester, const Key('factor-icon-🎵'));
      expect(find.byKey(const Key('factor-icon-🎵')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('factor-icon-preview')),
          matching: find.text('🎵'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('직접 추가에서 격자 아이콘을 고르면 새 칩 앞에 그 아이콘이 붙는다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      await openAddFactorSheet(tester);

      await tapInSheet(tester, const Key('factor-icon-preview'));
      await tapInSheet(tester, const Key('factor-icon-🎵'));
      await tester.enterText(find.byKey(const Key('factor-add-field')), '동아리');
      await tapInSheet(tester, const Key('factor-add-save'));

      expect(find.text('🎵 동아리'), findsOneWidget);
    });

    testWidgets('아이콘 "직접"에는 이모지 하나만 들어간다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      await openAddFactorSheet(tester);
      await tester.enterText(find.byKey(const Key('factor-add-field')), '동아리');

      await tapInSheet(tester, const Key('factor-icon-preview'));
      await tapInSheet(tester, const Key('factor-icon-custom'));
      await tester.enterText(find.byKey(const Key('factor-icon-field')), 'ab');
      await tester.pump();
      expect(find.text('이모지 하나만 넣어 주세요.'), findsOneWidget);
      await tapInSheet(tester, const Key('factor-add-save'));
      expect(find.text('🦄 동아리'), findsNothing, reason: '틀린 값으로는 저장하지 않는다');
      expect(find.byKey(const Key('factor-add-save')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('factor-icon-field')), '🦄');
      await tester.pump();
      expect(find.text('이모지 하나만 넣어 주세요.'), findsNothing);
      await tapInSheet(tester, const Key('factor-add-save'));

      expect(find.text('🦄 동아리'), findsOneWidget);
    });

    testWidgets('직접 만든 요인을 길게 누르면 아이콘·이름을 고치고, 지울 수도 있다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      await openAddFactorSheet(tester);
      await tapInSheet(tester, const Key('factor-icon-preview'));
      await tapInSheet(tester, const Key('factor-icon-🎵'));
      await tester.enterText(find.byKey(const Key('factor-add-field')), '동아리');
      await tapInSheet(tester, const Key('factor-add-save'));

      await tester.ensureVisible(find.byKey(const Key('factor-동아리')));
      await tester.longPress(find.byKey(const Key('factor-동아리')));
      await tester.pumpAndSettle();
      expect(find.text('요인 수정'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('factor-add-field')))
            .controller!
            .text,
        '동아리',
        reason: '지금 이름이 채워져 있다',
      );

      await tapInSheet(tester, const Key('factor-icon-preview'));
      await tapInSheet(tester, const Key('factor-icon-🎸'));
      await tester.enterText(find.byKey(const Key('factor-add-field')), '밴드');
      await tapInSheet(tester, const Key('factor-add-save'));

      expect(find.text('🎸 밴드'), findsOneWidget);
      expect(find.byKey(const Key('factor-동아리')), findsNothing);
      expect(
        tester
            .widget<ChoiceChipButton>(find.byKey(const Key('factor-밴드')))
            .selected,
        isTrue,
        reason: '고른 상태는 새 이름으로 이어진다',
      );

      await tester.longPress(find.byKey(const Key('factor-밴드')));
      await tester.pumpAndSettle();
      await tapInSheet(tester, const Key('factor-delete'));
      expect(find.text("'밴드' 요인을 지울까요?"), findsOneWidget);
      await tester.tap(find.text('지우기'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('factor-밴드')), findsNothing);
    });

    testWidgets('직접 만든 요인의 이름을 바꾸면 그 요인을 고른 기록도 새 이름이 된다', (tester) async {
      final container = await pumpApp(tester);
      final entries = container.read(entriesRepositoryProvider);
      final settings = container.read(settingsActionsProvider);
      await settings.addCustomFactor('동아리', emoji: '🎵');
      final entry = (await entries.list()).first;
      await entries.update(entry.copyWith(factors: ['동아리', '공부']));

      await settings.updateCustomFactor('동아리', label: '밴드', emoji: '🎸');

      final after = await entries.get(entry.id);
      expect(after!.factors, ['밴드', '공부']);
      final custom = (await container.read(settingsRepositoryProvider).get())
          .customFactors;
      expect(custom.single.label, '밴드');
      expect(custom.single.emoji, '🎸');
    });

    testWidgets('요인은 5개까지만 고를 수 있다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      await pickEmotionAndIntensity(tester);
      await tapNext(tester);
      for (final label in ['공부', '학교', '일', '친구', '가족', '연인']) {
        await tester.ensureVisible(find.byKey(Key('factor-$label')));
        await tester.tap(find.byKey(Key('factor-$label')));
        await tester.pump();
      }
      expect(find.text('최대 5개까지 고를 수 있어요'), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('factor-연인'))),
        containsSemantics(isSelected: false),
      );
      await tester.pumpAndSettle();
    });
  });

  testWidgets('코멘트를 기다리다 화면을 닫아도, 도착하면 토스트로 알리고 "보기"로 그 기록에 간다', (
    tester,
  ) async {
    useDesignScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(
            FakeNotificationService(),
          ),

          clockProvider.overrideWithValue(() => fixedNow),
          // 실제 AI처럼 오래 걸린다.
          aiCommentServiceProvider.overrideWithValue(
            FakeAiCommentService(
              delay: const Duration(seconds: 8),
              clock: () => fixedNow,
            ),
          ),
        ],
        child: const RebornApp(),
      ),
    );
    await tester.pumpAndSettle();
    await openRecordForm(tester);
    await fillNewRecord(tester, '기다리다 닫은 기록');
    await tester.pump();
    await tester.tap(find.text('저장'));
    // 기다리는 동안 스켈레톤이 계속 깜빡이므로 pumpAndSettle 대신 시간을 정해 넘긴다.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(RecordResultScreen), findsOneWidget);
    expect(find.text('일기를 읽고 있어요…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 4500));
    expect(find.text('코멘트를 정리하고 있어요…'), findsOneWidget);

    // 결과 화면을 닫고 기록 탭으로.
    await tester.tap(find.text('확인'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(RecordResultScreen), findsNothing);
    expect(find.text('AI 코멘트가 도착했어요'), findsNothing);

    // 코멘트가 도착하면(저장 후 8초) 토스트.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('AI 코멘트가 도착했어요'), findsOneWidget);
    await tester.tap(find.text('보기'));
    await tester.pumpAndSettle();
    expect(find.text('기다리다 닫은 기록'), findsWidgets);
    expect(find.byKey(const Key('ai-comment')), findsOneWidget);
  });

  testWidgets('결과 화면에서 기다리면 코멘트가 그 자리에 나타나고 토스트는 뜨지 않는다', (tester) async {
    useDesignScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(
            FakeNotificationService(),
          ),

          clockProvider.overrideWithValue(() => fixedNow),
          aiCommentServiceProvider.overrideWithValue(
            FakeAiCommentService(
              delay: const Duration(seconds: 2),
              clock: () => fixedNow,
            ),
          ),
        ],
        child: const RebornApp(),
      ),
    );
    await tester.pumpAndSettle();
    await openRecordForm(tester);
    await fillNewRecord(tester, '결과 화면에서 기다린 기록');
    await tester.pump();
    await tester.tap(find.text('저장'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('ai-comment-pending')), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('ai-comment')), findsOneWidget);
    expect(find.text('AI 코멘트가 도착했어요'), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('T-33: 위기 표현이면 안내를 보여 주고 저장은 그대로 진행한다', (tester) async {
    final container = await pumpApp(tester);
    await openRecordForm(tester);

    await fillNewRecord(tester, '요즘 너무 힘들어서 죽고 싶다');
    await tapSave(tester);

    expect(find.text('마음이 많이 힘드신 것 같아요'), findsOneWidget);
    await tester.tap(find.text('확인했어요'));
    await tester.pumpAndSettle();

    final saved =
        (await container.read(entriesRepositoryProvider).list()).first;
    expect(saved.body, contains('죽고 싶다'));
  });

  testWidgets('T-33: 일반 문장에는 안내가 나오지 않는다', (tester) async {
    await pumpApp(tester);
    await openRecordForm(tester);

    await fillNewRecord(tester, '오늘은 친구와 즐거웠다');
    await tapSave(tester);

    expect(find.text('마음이 많이 힘드신 것 같아요'), findsNothing);
  });

  testWidgets('T-14: 상세에서 삭제하면 기록이 사라진다', (tester) async {
    final container = await pumpApp(tester);
    final entries = container.read(entriesRepositoryProvider);
    final target = (await entries.list()).first;
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(target.body).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(find.text('기록을 삭제할까요?'), findsOneWidget);
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();

    expect(await entries.get(target.id), isNull);
  });

  testWidgets('수정은 단계 없이 한 페이지이고, 저장된 요인·시각을 그대로 불러온다', (tester) async {
    final container = await pumpApp(tester);
    final target =
        (await container.read(entriesRepositoryProvider).list()).first;
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(target.body).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();

    expect(find.text('기록 수정'), findsOneWidget);
    expect(find.byKey(const Key('record-progress')), findsNothing);
    expect(find.byKey(const Key('record-next')), findsNothing);
    expect(find.byKey(const Key('record-body')), findsOneWidget);
    for (final f in target.factors) {
      await tester.ensureVisible(find.byKey(Key('factor-$f')));
      expect(
        tester.getSemantics(find.byKey(Key('factor-$f'))),
        containsSemantics(isSelected: true),
      );
    }
  });

  testWidgets('기록 상세: 강도 단계와 AI 코멘트·제안이 보인다', (tester) async {
    final container = await pumpApp(tester);
    final target =
        (await container.read(entriesRepositoryProvider).list()).first;
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(target.body).first);
    await tester.pumpAndSettle();

    expect(find.text(target.feedback!.comment), findsOneWidget);
    expect(find.byKey(const Key('ai-suggestion-0')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('entry-level')),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('3단계 · 영향 있음'), findsOneWidget);
  });

  group('작성 중 나가기 확인', () {
    const ask = '작성 중인 기록을 버릴까요?';

    Future<void> tapBack(WidgetTester tester) async {
      await tester.tap(find.byType(PageBackButton));
      await tester.pumpAndSettle();
    }

    testWidgets('아무것도 안 고르고 뒤로 가면 묻지 않고 닫힌다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);

      await tapBack(tester);
      expect(find.text(ask), findsNothing);
      expect(find.byType(RecordFormScreen), findsNothing);
    });

    testWidgets('감정을 고르고 뒤로 가면 묻고, "계속 쓰기"면 남고 "나가기"면 저장 없이 닫힌다', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      final before =
          (await container.read(entriesRepositoryProvider).list()).length;
      await openRecordForm(tester);
      await tester.tap(find.byKey(const Key('emotion-sadness')));
      await tester.pump();

      await tapBack(tester);
      expect(find.text(ask), findsOneWidget);
      await tester.tap(find.text('계속 쓰기'));
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('emotion-sadness'))),
        containsSemantics(isSelected: true),
      );

      await tapBack(tester);
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormScreen), findsNothing);
      expect(
        (await container.read(entriesRepositoryProvider).list()).length,
        before,
      );
    });

    testWidgets('감정만 골라도 화면을 오른쪽으로 밀면 닫지 않고 묻는다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      await tester.tap(find.byKey(const Key('emotion-sadness')));
      await tester.pump();

      await tester.dragFrom(const Offset(201, 600), const Offset(320, 0));
      await tester.pumpAndSettle();
      expect(find.text(ask), findsOneWidget);
      expect(find.byType(RecordFormScreen), findsOneWidget);
    });

    testWidgets('2·3단계에서 뒤로 가면 묻지 않고 이전 단계로, 고른 값은 남는다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      expect(
        tester.getSemantics(find.byKey(const Key('record-progress'))),
        containsSemantics(label: '3단계 중 1단계'),
      );
      await fillNewRecord(tester, '쓰는 중');
      expect(
        tester.getSemantics(find.byKey(const Key('record-progress'))),
        containsSemantics(label: '3단계 중 3단계'),
      );

      await tapBack(tester);
      expect(find.text(ask), findsNothing);
      expect(find.text('무엇 때문이었나요?'), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('factor-공부'))),
        containsSemantics(isSelected: true),
      );

      await tapBack(tester);
      expect(find.text('지금 어떤 마음인가요?'), findsOneWidget);

      // 1단계에서는 나가기 확인.
      await tapBack(tester);
      expect(find.text(ask), findsOneWidget);
      await tester.tap(find.text('계속 쓰기'));
      await tester.pumpAndSettle();

      // 다시 끝까지 가면 본문이 그대로 남아 있다.
      await tapNext(tester);
      await tapNext(tester);
      expect(find.text('쓰는 중'), findsOneWidget);
    });

    testWidgets('저장하면 묻지 않고 결과 화면으로 바뀐다', (tester) async {
      await pumpApp(tester);
      await openRecordForm(tester);
      await fillNewRecord(tester, '저장할 기록');
      await tapSave(tester);

      expect(find.text(ask), findsNothing);
      expect(find.byType(RecordFormScreen), findsNothing);
    });
  });
}

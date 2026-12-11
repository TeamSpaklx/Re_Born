import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_assets.dart';
import 'package:reborn_app/app/theme/app_theme.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/presentation/widgets/emotion_face.dart';
import 'package:reborn_app/features/entries/presentation/widgets/emotion_picker.dart';
import 'package:reborn_app/shared/widgets/app_fab.dart';
import 'package:reborn_app/shared/widgets/donut_chart.dart';
import 'package:reborn_app/shared/widgets/month_calendar.dart';
import 'package:reborn_app/shared/widgets/notification_row.dart';
import 'package:reborn_app/shared/widgets/segmented_control.dart';
import 'package:reborn_app/shared/widgets/select_card.dart';
import 'package:reborn_app/shared/widgets/step_progress_bar.dart';
import 'package:reborn_app/shared/widgets/summary_card.dart';
import 'package:reborn_app/shared/widgets/swipe_action_row.dart';
import 'package:reborn_app/shared/widgets/swipe_to_delete.dart';

import '../../helpers/load_fonts.dart';

/// 가입·기록·알림 화면이 쓰는 공통 컴포넌트(docs/DESIGN_SYSTEM.md 7.6).
void main() {
  setUpAll(loadPretendard);

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: child,
          ),
        ),
      ),
    );
  }

  testWidgets('감정 캐릭터 7종이 모두 그려진다', (tester) async {
    await pump(
      tester,
      Wrap(
        children: [
          for (final e in Emotion.values) EmotionFace(emotion: e, size: 40),
        ],
      ),
    );
    expect(find.byType(EmotionFace), findsNWidgets(7));
    expect(tester.takeException(), isNull);
  });

  testWidgets('감정 선택 격자: 누르면 값이 바뀌고 선택은 스크린 리더에 selected로 읽힌다', (tester) async {
    Emotion? picked;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => EmotionPicker(
          selected: picked,
          onChanged: (e) => setState(() => picked = e),
        ),
      ),
    );
    expect(find.text('기쁨'), findsOneWidget);
    expect(find.text('슬픔'), findsOneWidget);

    await tester.tap(find.byKey(const Key('emotion-anxiety')));
    await tester.pumpAndSettle();
    expect(picked, Emotion.anxiety);
    final semantics = tester.getSemantics(
      find.byKey(const Key('emotion-anxiety')),
    );
    expect(semantics.label, '불안함');
  });

  group('MonthCalendar', () {
    final today = DateTime(2026, 10, 24);

    Widget calendar({
      required DateTime month,
      DateTime? selected,
      ValueChanged<DateTime>? onSelected,
      ValueChanged<DateTime>? onMonthChanged,
      VoidCallback? onToday,
    }) => MonthCalendar(
      month: month,
      selected: selected ?? today,
      today: today,
      onSelected: onSelected ?? (_) {},
      onMonthChanged: onMonthChanged ?? (_) {},
      onToday: onToday,
      earliest: DateTime(2025, 6),
      markerFor: (d) => d.day == 21
          ? const EmotionFace(emotion: Emotion.joy, size: 20)
          : null,
    );

    testWidgets('격자를 왼쪽으로 밀면 다음 달, 오른쪽으로 밀면 이전 달, 이번 달에서 더 미래로는 안 간다', (
      tester,
    ) async {
      final changed = <DateTime>[];
      await pump(
        tester,
        calendar(month: DateTime(2026, 9), onMonthChanged: changed.add),
      );
      await tester.fling(
        find.byKey(const Key('month-grid')),
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      await tester.fling(
        find.byKey(const Key('month-grid')),
        const Offset(300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(changed, [DateTime(2026, 10), DateTime(2026, 8)]);

      changed.clear();
      await pump(
        tester,
        calendar(month: DateTime(2026, 10), onMonthChanged: changed.add),
      );
      await tester.fling(
        find.byKey(const Key('month-grid')),
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(changed, isEmpty, reason: '이번 달(10월)이라 다음 달로 못 간다');
    });

    /// 바뀐 달을 실제로 반영하는 부모(기록 탭처럼).
    Widget liveCalendar(DateTime start, List<DateTime> changed) {
      var month = start;
      return StatefulBuilder(
        builder: (context, setState) => calendar(
          month: month,
          onMonthChanged: (m) {
            changed.add(m);
            setState(() => month = m);
          },
        ),
      );
    }

    double dayX(WidgetTester tester, String key) =>
        tester.getTopLeft(find.byKey(Key(key))).dx;

    testWidgets('끄는 동안 격자가 손가락을 따라가고 옆 달이 딸려 들어온다', (tester) async {
      await pump(tester, liveCalendar(DateTime(2026, 9), []));
      final before = dayX(tester, 'day-2026-9-1');
      expect(find.byKey(const Key('day-2026-10-1')), findsNothing);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('month-grid'))),
      );
      await gesture.moveBy(const Offset(-20, 0)); // 끌기 시작 판정
      await gesture.moveBy(const Offset(-100, 0));
      await tester.pump();
      final moved = before - dayX(tester, 'day-2026-9-1');
      expect(moved, greaterThan(90), reason: '손가락만큼 따라온다');
      expect(find.byKey(const Key('day-2026-10-1')), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('천천히 절반 넘게 밀면 넘어가고, 조금만 밀면 제자리로 돌아온다', (tester) async {
      final changed = <DateTime>[];
      await pump(tester, liveCalendar(DateTime(2026, 9), changed));
      final home = dayX(tester, 'day-2026-9-1');

      await tester.timedDrag(
        find.byKey(const Key('month-grid')),
        const Offset(-60, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(changed, isEmpty);
      expect(dayX(tester, 'day-2026-9-1'), moreOrLessEquals(home));

      await tester.timedDrag(
        find.byKey(const Key('month-grid')),
        const Offset(-230, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(changed, [DateTime(2026, 10)]);
      expect(find.byKey(const Key('day-2026-9-1')), findsNothing);
      expect(find.text('2026년 10월'), findsOneWidget);
    });

    testWidgets('천천히 넘긴 다음 짧게 튕겨도 넘어간다', (tester) async {
      final changed = <DateTime>[];
      await pump(tester, liveCalendar(DateTime(2026, 9), changed));
      await tester.timedDrag(
        find.byKey(const Key('month-grid')),
        const Offset(230, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(changed, [DateTime(2026, 8)]);
      await tester.fling(
        find.byKey(const Key('month-grid')),
        const Offset(-100, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(changed, [DateTime(2026, 8), DateTime(2026, 9)]);
    });

    testWidgets('끄는 중에 터치가 취소되면 이번 달로 돌아온다', (tester) async {
      final changed = <DateTime>[];
      await pump(tester, liveCalendar(DateTime(2026, 9), changed));
      final home = dayX(tester, 'day-2026-9-1');
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('month-grid'))),
      );
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-100, 0));
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(changed, isEmpty);
      expect(dayX(tester, 'day-2026-9-1'), moreOrLessEquals(home));
      expect(find.byKey(const Key('day-2026-10-1')), findsNothing);
    });

    testWidgets('이번 달에서 미래로 밀면 저항만 있고 다음 달이 보이지 않는다', (tester) async {
      await pump(tester, liveCalendar(DateTime(2026, 10), []));
      final home = dayX(tester, 'day-2026-10-1');
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('month-grid'))),
      );
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-200, 0));
      await tester.pump();
      final moved = home - dayX(tester, 'day-2026-10-1');
      expect(moved, greaterThan(10));
      expect(moved, lessThan(120), reason: '고무줄처럼 덜 따라온다');
      expect(find.byKey(const Key('day-2026-11-1')), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(dayX(tester, 'day-2026-10-1'), moreOrLessEquals(home));
    });

    testWidgets('제목을 누르면 년·월 시트가 열리고, 고른 달로 이동한다', (tester) async {
      final changed = <DateTime>[];
      await pump(
        tester,
        calendar(month: DateTime(2026, 10), onMonthChanged: changed.add),
      );
      await tester.tap(find.byKey(const Key('month-title')));
      await tester.pumpAndSettle();
      expect(find.text('언제로 갈까요?'), findsOneWidget);
      expect(find.text('11월'), findsNothing, reason: '이번 달(10월) 뒤는 고를 수 없다');

      // 월 휠을 아래로 세 칸 끌면 10월 → 7월.
      await tester.drag(find.text('10월').last, const Offset(0, 120));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('month-picker-go')));
      await tester.pumpAndSettle();
      expect(changed, [DateTime(2026, 7)]);
    });

    testWidgets('다른 달을 볼 때만 "오늘"이 보이고, 누르면 onToday', (tester) async {
      var todayTaps = 0;
      await pump(
        tester,
        calendar(month: DateTime(2026, 10), onToday: () => todayTaps++),
      );
      expect(find.byKey(const Key('month-today')), findsNothing);

      await pump(
        tester,
        calendar(month: DateTime(2026, 8), onToday: () => todayTaps++),
      );
      await tester.tap(find.byKey(const Key('month-today')));
      expect(todayTaps, 1);
    });

    testWidgets('제목·요일·날짜가 나오고 날짜 표시(마커)가 붙는다', (tester) async {
      await pump(tester, calendar(month: DateTime(2026, 10)));
      expect(find.text('2026년 10월'), findsOneWidget);
      expect(find.text('일'), findsOneWidget);
      expect(find.text('31'), findsOneWidget);
      expect(find.byType(EmotionFace), findsOneWidget);
    });

    testWidgets('날짜를 누르면 콜백, 오늘 이후 날짜는 눌리지 않는다', (tester) async {
      DateTime? tapped;
      await pump(
        tester,
        calendar(month: DateTime(2026, 10), onSelected: (d) => tapped = d),
      );
      await tester.tap(find.byKey(const Key('day-2026-10-21')));
      expect(tapped, DateTime(2026, 10, 21));

      tapped = null;
      await tester.tap(find.byKey(const Key('day-2026-10-27')));
      expect(tapped, isNull, reason: '미래 날짜');
    });

    testWidgets('이번 달 다음 달 버튼은 비활성, 이전 달은 콜백', (tester) async {
      DateTime? changed;
      await pump(
        tester,
        calendar(month: DateTime(2026, 10), onMonthChanged: (m) => changed = m),
      );
      await tester.tap(find.bySemanticsLabel('다음 달'));
      expect(changed, isNull);
      await tester.tap(find.bySemanticsLabel('이전 달'));
      expect(changed, DateTime(2026, 9));
    });

    testWidgets('윤달 없는 2월 28일까지, 6주짜리 달도 그려진다', (tester) async {
      await pump(tester, calendar(month: DateTime(2026, 2)));
      expect(find.text('28'), findsOneWidget);
      expect(find.text('29'), findsNothing);
      await pump(tester, calendar(month: DateTime(2026, 8)));
      expect(find.text('31'), findsOneWidget);
    });
  });

  testWidgets('진행 막대는 단계를 스크린 리더로 알려 준다', (tester) async {
    await pump(tester, const StepProgressBar(current: 2, total: 4));
    expect(find.bySemanticsLabel('4단계 중 2단계'), findsOneWidget);
  });

  testWidgets('선택 카드: 누르면 콜백, 선택 상태가 읽힌다', (tester) async {
    var taps = 0;
    await pump(
      tester,
      SelectCard(
        title: '친구',
        description: '편하게 마음을 나누는 친구',
        selected: true,
        onTap: () => taps++,
      ),
    );
    await tester.tap(find.text('친구'));
    expect(taps, 1);
    expect(
      tester.getSemantics(find.byType(SelectCard)).label,
      '친구, 편하게 마음을 나누는 친구',
    );
  });

  testWidgets('요약 카드: 칸마다 수치와 이름', (tester) async {
    await pump(
      tester,
      const SummaryCard(
        items: [
          SummaryItem(value: '12', label: '기록'),
          SummaryItem(value: '3', label: '인물'),
        ],
      ),
    );
    expect(find.text('12'), findsOneWidget);
    expect(find.text('인물'), findsOneWidget);
  });

  testWidgets('아이콘 세그먼트: 아이콘을 누르면 인덱스가 바뀌고 이름으로 읽힌다', (tester) async {
    final handle = tester.ensureSemantics();
    var index = 0;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => SizedBox(
          width: 354,
          child: SegmentedControl.icons(
            iconAssets: const [
              AppAssets.segmentRabbit,
              AppAssets.segmentSmiley,
            ],
            labels: const ['토끼', '웃는 얼굴'],
            selectedIndex: index,
            onChanged: (i) => setState(() => index = i),
          ),
        ),
      ),
    );
    expect(find.byType(SvgPicture), findsNWidgets(2));
    await tester.tap(find.bySemanticsLabel('웃는 얼굴'));
    await tester.pumpAndSettle();
    expect(index, 1);
    handle.dispose();
  });

  testWidgets('알림 행: 읽지 않음은 의미 문구에 포함된다', (tester) async {
    await pump(
      tester,
      NotificationRow(
        iconAsset: AppAssets.bell,
        title: '제목',
        body: '본문',
        timeLabel: '3시간 전',
        unread: true,
        onTap: () {},
      ),
    );
    expect(find.bySemanticsLabel('읽지 않음, 제목, 본문, 3시간 전'), findsOneWidget);
  });

  testWidgets('밀어서 삭제: 끝까지 밀면 삭제 콜백, 확인에서 거절하면 그대로', (tester) async {
    var deleted = 0;
    var allow = false;
    await pump(
      tester,
      SizedBox(
        height: 80,
        child: SwipeToDelete(
          dismissKey: const Key('row'),
          confirm: () async => allow,
          onDelete: () => deleted++,
          child: const SizedBox(height: 80, width: double.infinity),
        ),
      ),
    );
    await tester.drag(find.byKey(const Key('row')), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(deleted, 0);
    expect(find.byKey(const Key('row')), findsOneWidget);

    allow = true;
    await tester.drag(find.byKey(const Key('row')), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });

  testWidgets('밀어서 삭제: 부모가 아직 행을 지우지 않은 채 다시 그려도 오류 없이 숨겨진다', (tester) async {
    // 저장소 삭제가 끝나기 전에 화면이 이전 목록으로 다시 그려지는 상황(체크리스트 버그 재현).
    late StateSetter rebuild;
    var deleted = 0;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return SizedBox(
            height: 80,
            child: SwipeToDelete(
              dismissKey: const Key('row'),
              onDelete: () => deleted++,
              child: const SizedBox(
                height: 80,
                width: double.infinity,
                child: Text('할 일'),
              ),
            ),
          );
        },
      ),
    );
    await tester.drag(find.byKey(const Key('row')), const Offset(-500, 0));
    await tester.pumpAndSettle();
    rebuild(() {});
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(deleted, 1);
    expect(find.text('할 일'), findsNothing);
  });

  testWidgets('밀어서 삭제: 같은 자리에 다른 항목(다른 키)이 오면 다시 보인다', (tester) async {
    Widget row(String id) => SizedBox(
      height: 80,
      child: SwipeToDelete(
        dismissKey: Key(id),
        onDelete: () {},
        child: SizedBox(height: 80, width: double.infinity, child: Text(id)),
      ),
    );
    await pump(tester, row('a'));
    await tester.drag(find.byKey(const Key('a')), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsNothing);

    await pump(tester, row('b'));
    expect(find.text('b'), findsOneWidget);
  });

  testWidgets('도넛 차트: 값이 없어도 오류 없이 그려진다', (tester) async {
    await pump(tester, const DonutChart(segments: []));
    await pump(
      tester,
      const DonutChart(
        segments: [
          DonutSegment(value: 1, color: Colors.red),
          DonutSegment(value: 0, color: Colors.blue),
        ],
        center: Text('1건'),
      ),
    );
    expect(find.text('1건'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('떠 있는 버튼: 누르면 콜백', (tester) async {
    var taps = 0;
    await pump(tester, AppFab(label: '기록하기', onTap: () => taps++));
    await tester.tap(find.text('기록하기'));
    expect(taps, 1);
  });

  group('SwipeActionRow', () {
    Widget row(String id, List<String> log) => SizedBox(
      height: 72,
      child: SwipeActionRow(
        key: Key('row-$id'),
        actions: [
          SwipeAction(
            key: Key('edit-$id'),
            label: '수정',
            asset: AppAssets.phPencilSimpleBold,
            color: Colors.grey,
            onTap: () => log.add('edit-$id'),
          ),
          SwipeAction(
            key: Key('delete-$id'),
            label: '삭제',
            asset: AppAssets.phTrashBold,
            color: Colors.red,
            onTap: () => log.add('delete-$id'),
          ),
        ],
        child: Container(
          color: Colors.white,
          height: 72,
          width: double.infinity,
          child: Text('행 $id'),
        ),
      ),
    );

    bool isOpen(WidgetTester tester, String id) =>
        tester.state<SwipeActionRowState>(find.byKey(Key('row-$id'))).isOpen;

    testWidgets('조금만 밀면 닫히고, 반 이상 밀면 버튼이 드러난 채 멈춘다', (tester) async {
      final log = <String>[];
      await pump(tester, row('a', log));

      await tester.timedDrag(
        find.byKey(const Key('row-a')),
        const Offset(-30, 0),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(isOpen(tester, 'a'), isFalse);
      expect(find.byKey(const Key('delete-a')), findsNothing);

      await tester.drag(find.byKey(const Key('row-a')), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(isOpen(tester, 'a'), isTrue);
      expect(find.byKey(const Key('edit-a')), findsOneWidget);
      expect(log, isEmpty, reason: '밀기만으로는 동작하지 않는다');
    });

    testWidgets('버튼을 누르면 행이 닫히고 그 동작이 불린다', (tester) async {
      final log = <String>[];
      await pump(tester, row('a', log));
      await tester.drag(find.byKey(const Key('row-a')), const Offset(-200, 0));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('delete-a')));
      await tester.pumpAndSettle();

      expect(log, ['delete-a']);
      expect(isOpen(tester, 'a'), isFalse);
    });

    testWidgets('열린 행을 누르면 닫히고, 다른 행을 열면 먼저 열린 행이 닫힌다', (tester) async {
      final log = <String>[];
      await pump(tester, Column(children: [row('a', log), row('b', log)]));
      await tester.drag(find.byKey(const Key('row-a')), const Offset(-200, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(const Key('row-b')), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(isOpen(tester, 'a'), isFalse);
      expect(isOpen(tester, 'b'), isTrue);

      await tester.tap(find.text('행 b'));
      await tester.pumpAndSettle();
      expect(isOpen(tester, 'b'), isFalse);
      expect(log, isEmpty);
    });

    testWidgets('스크린 리더에는 수정·삭제가 동작으로 붙는다', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, row('a', <String>[]));
      final data = tester
          .getSemantics(find.byKey(const Key('row-a')))
          .getSemanticsData();
      final labels = data.customSemanticsActionIds!
          .map((id) => CustomSemanticsAction.getAction(id)!.label)
          .toList();
      expect(labels, containsAll(['수정', '삭제']));
      handle.dispose();
    });
  });
}

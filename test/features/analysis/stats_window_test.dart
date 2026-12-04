import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/analysis/stats_window.dart';

void main() {
  final now = DateTime(2026, 12, 4, 12);

  test('1주 창은 오늘 포함 7일', () {
    final w = StatsWindow.of(StatsPeriod.week, now);
    expect(w.start, DateTime(2026, 11, 28));
    expect(w.end, DateTime(2026, 12, 4));
    expect(w.unit, StatsBucketUnit.day);
    expect(w.bucketStarts(), hasLength(7));
    expect(w.rangeLabel, '2026년 11월 28일~12월 4일');
    expect(w.next(), isNull);
  });

  test('offset 1은 바로 전 7일', () {
    final w = StatsWindow.of(StatsPeriod.week, now, offset: 1);
    expect(w.start, DateTime(2026, 11, 21));
    expect(w.end, DateTime(2026, 11, 27));
    expect(w.next()!.offset, 0);
    expect(w.previous().offset, 2);
  });

  test('1달 창은 하루 묶음 30개', () {
    final w = StatsWindow.of(StatsPeriod.month, now);
    expect(w.start, DateTime(2026, 11, 5));
    expect(w.bucketStarts(), hasLength(30));
  });

  test('6개월 창은 7일 묶음 26개', () {
    final w = StatsWindow.of(StatsPeriod.halfYear, now);
    expect(w.unit, StatsBucketUnit.week);
    expect(w.bucketStarts(), hasLength(26));
    expect(w.bucketStarts().first, w.start);
    expect(w.end.difference(w.start).inDays, 181);
  });

  test('1년 창은 달력 달 12개', () {
    final w = StatsWindow.of(StatsPeriod.year, DateTime(2028, 2, 29));
    expect(w.start, DateTime(2027, 3, 1));
    expect(w.end, DateTime(2028, 2, 29));
    expect(w.unit, StatsBucketUnit.month);
    expect(w.bucketStarts().map((d) => d.month), [
      3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 1, 2, //
    ]);
    expect(w.rangeLabel, '2027년 3월~2028년 2월');
  });

  test('1년 지난 창은 마지막 달 말일까지', () {
    final w = StatsWindow.of(StatsPeriod.year, now, offset: 1);
    expect(w.start, DateTime(2025, 1, 1));
    expect(w.end, DateTime(2025, 12, 31));
  });

  test('해가 다르면 끝 날짜에도 연도를 적는다', () {
    final w = StatsWindow.of(StatsPeriod.week, DateTime(2026, 1, 3));
    expect(w.rangeLabel, '2025년 12월 28일~2026년 1월 3일');
  });

  test('창은 now를 넘지 않는다', () {
    final w = StatsWindow.of(StatsPeriod.year, now);
    expect(w.end, DateTime(2026, 12, 4));
    expect(w.contains(DateTime(2026, 12, 5)), isFalse);
    expect(w.contains(DateTime(2026, 12, 4, 23, 59)), isTrue);
    expect(w.contains(DateTime(2026, 1, 1)), isTrue);
    expect(w.contains(DateTime(2025, 12, 31, 23)), isFalse);
  });
}

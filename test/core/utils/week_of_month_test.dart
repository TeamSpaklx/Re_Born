import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/core/utils/dates.dart';

void main() {
  test('몇 월 몇째 주: 두 달에 걸친 주는 목요일이 있는 달로 센다', () {
    expect(weekOfMonth(DateTime(2026, 11, 29)), (month: 11, week: 4));
    expect(weekOfMonth(DateTime(2026, 11, 23)), (month: 11, week: 4));
    expect(weekOfMonth(DateTime(2026, 11, 2)), (month: 11, week: 1));
    // 11/30(월)~12/6(일): 목요일 12/3 → 12월 첫째 주.
    expect(weekOfMonth(DateTime(2026, 11, 30)), (month: 12, week: 1));
    // 10/26(월)~11/1(일): 목요일 10/29 → 10월 다섯째 주.
    expect(weekOfMonth(DateTime(2026, 11, 1)), (month: 10, week: 5));
    expect(koreanOrdinal(4), '넷째');
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/core/platform/notification_service.dart';

/// 할 일 알림 제목은 문구 목록에서 할 일 id로 하나를 고른다.
/// 같은 할 일은 늘 같은 문구(앱을 다시 켜 다시 예약해도 그대로), 할 일끼리는 문구가 달라진다.
void main() {
  test('목록에 있는 문구 중 하나를 고른다', () {
    for (final id in ['t1', 't2', 'abc', '']) {
      expect(todoReminderTitles, contains(todoReminderTitle(id)));
    }
  });

  test('같은 할 일은 늘 같은 문구다', () {
    expect(todoReminderTitle('t1'), todoReminderTitle('t1'));
  });

  test('할 일이 여럿이면 문구가 섞여 나온다', () {
    final titles = {for (var i = 0; i < 50; i++) todoReminderTitle('todo-$i')};
    expect(titles.length, greaterThan(1));
  });

  test('기존 문구 "할 일 시간이에요"도 목록에 남아 있다', () {
    expect(todoReminderTitles, contains('할 일 시간이에요'));
  });
}

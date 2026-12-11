import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/core/platform/notification_service.dart';
import 'package:reborn_app/features/todos/models/todo.dart';

void main() {
  final now = DateTime(2026, 12, 11, 14, 30);

  group('Todo.nextAt: 고른 시각이 오늘 지났으면 내일', () {
    test('아직 안 온 시각이면 오늘', () {
      expect(Todo.nextAt(18, 0, now), DateTime(2026, 12, 11, 18));
    });
    test('지났거나 지금이면 내일', () {
      expect(Todo.nextAt(9, 0, now), DateTime(2026, 12, 12, 9));
      expect(Todo.nextAt(14, 30, now), DateTime(2026, 12, 12, 14, 30));
    });
    test('달·해가 바뀌어도 맞다', () {
      expect(
        Todo.nextAt(8, 0, DateTime(2026, 12, 31, 23)),
        DateTime(2027, 1, 1, 8),
      );
    });
  });

  test('day: 시간이 있으면 그 날짜, 없으면 담은 날짜', () {
    final plain = Todo(id: 'a', title: 'a', createdAt: now);
    expect(plain.day, DateTime(2026, 12, 11));
    final timed = Todo(
      id: 'b',
      title: 'b',
      createdAt: now,
      remindAt: DateTime(2026, 12, 12, 9),
    );
    expect(timed.day, DateTime(2026, 12, 12));
  });

  test('copyWith: 시간을 바꾸거나 지울 수 있고, 안 넘기면 그대로', () {
    final t = Todo(
      id: 'a',
      title: 'a',
      createdAt: now,
      remindAt: DateTime(2026, 12, 11, 18),
    );
    expect(t.copyWith(title: 'b').remindAt, DateTime(2026, 12, 11, 18));
    expect(
      t.copyWith(remindAt: DateTime(2026, 12, 11, 20)).remindAt,
      DateTime(2026, 12, 11, 20),
    );
    expect(t.copyWith(clearRemindAt: true).remindAt, isNull);
  });

  test('sortByTime: 시간 있는 것이 이른 순으로 먼저, 나머지는 최근에 담은 것부터', () {
    Todo todo(String id, {DateTime? at, int minute = 0}) => Todo(
      id: id,
      title: id,
      createdAt: DateTime(2026, 12, 11, 10, minute),
      remindAt: at,
    );
    final sorted = Todo.sortByTime([
      todo('plain-old', minute: 1),
      todo('late', at: DateTime(2026, 12, 11, 20)),
      todo('plain-new', minute: 5),
      todo('early', at: DateTime(2026, 12, 11, 9)),
    ]);
    expect(sorted.map((t) => t.id), [
      'early',
      'late',
      'plain-new',
      'plain-old',
    ]);
  });

  test('todoNotificationId: 같은 할 일은 같은 id, AI 코멘트 id와 겹치지 않는 범위', () {
    expect(todoNotificationId('t1'), todoNotificationId('t1'));
    expect(todoNotificationId('t1'), isNot(todoNotificationId('t2')));
    for (final id in ['t1', 't100', 'abc', '']) {
      final n = todoNotificationId(id);
      expect(n, greaterThan(1000 + 0x3fffffff), reason: 'AI 코멘트 id 최대값보다 크다');
      expect(n, greaterThanOrEqualTo(0x50000000));
      expect(n, lessThanOrEqualTo(0x7fffffff));
    }
  });
}

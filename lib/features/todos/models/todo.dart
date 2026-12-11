/// 체크리스트 항목의 출처: 직접 입력 / AI 행동 제안(F-08)에서 담음.
enum TodoSource { manual, suggestion }

/// 체크리스트 항목 (SPEC F-04, 테이블 `todos`).
class Todo {
  const Todo({
    required this.id,
    required this.title,
    required this.createdAt,
    this.done = false,
    this.doneAt,
    this.source = TodoSource.manual,
    this.entryId,
    this.remindAt,
  });

  final String id;

  /// 제목 1~100자.
  final String title;
  final bool done;
  final DateTime? doneAt;
  final TodoSource source;

  /// AI 제안을 담았다면 그 제안이 나온 일기.
  final String? entryId;
  final DateTime createdAt;

  /// 고른 할 일 시각(선택). 이 시각에 기기 알림을 보내고(알림 설정이 켜져 있을 때), 목록은 이 시각 순으로 놓는다.
  final DateTime? remindAt;

  /// 이 할 일이 속한 날짜: 시각이 있으면 그 날, 없으면 담은 날(기록 달력·체크리스트 묶음 기준).
  DateTime get day {
    final t = remindAt ?? createdAt;
    return DateTime(t.year, t.month, t.day);
  }

  Todo copyWith({
    String? title,
    bool? done,
    DateTime? doneAt,
    DateTime? remindAt,
    bool clearRemindAt = false,
  }) {
    return Todo(
      id: id,
      title: title ?? this.title,
      done: done ?? this.done,
      doneAt: (done ?? this.done) ? (doneAt ?? this.doneAt) : null,
      source: source,
      entryId: entryId,
      createdAt: createdAt,
      remindAt: clearRemindAt ? null : (remindAt ?? this.remindAt),
    );
  }

  /// 시각 휠에서 [hour]:[minute]을 골랐을 때의 할 일 시각: 오늘 아직 안 왔으면 오늘, 지났으면 내일.
  static DateTime nextAt(int hour, int minute, DateTime now) {
    final today = DateTime(now.year, now.month, now.day, hour, minute);
    return today.isAfter(now)
        ? today
        : DateTime(now.year, now.month, now.day + 1, hour, minute);
  }

  /// 체크리스트 순서: 시각이 있는 것이 이른 순으로 먼저, 나머지는 최근에 담은 것부터.
  static List<Todo> sortByTime(Iterable<Todo> todos) {
    return [...todos]..sort((a, b) {
      final at = a.remindAt, bt = b.remindAt;
      if (at != null && bt != null) return at.compareTo(bt);
      if (at != null) return -1;
      if (bt != null) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });
  }
}

abstract final class TodoValidator {
  static const maxTitleLength = 100;

  static String? validateTitle(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return '제목을 입력해 주세요.';
    if (trimmed.length > maxTitleLength) {
      return '제목은 $maxTitleLength자 이내로 입력해 주세요.';
    }
    return null;
  }
}

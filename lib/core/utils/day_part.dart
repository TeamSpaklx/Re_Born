/// 하루 중 언제인지(기록 시각에서 자동으로 정한다).
/// 아침 5~11시, 점심 11~17시, 저녁 17~21시, 밤 21~다음 날 5시.
enum DayPart {
  morning('아침', 8, 0),
  noon('점심', 12, 30),
  evening('저녁', 19, 0),
  night('밤', 22, 30);

  const DayPart(this.label, this.hour, this.minute);

  final String label;

  /// 시간대 칩을 눌렀을 때 넣는 대표 시각.
  final int hour;
  final int minute;

  /// [day]의 대표 시각.
  DateTime on(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);
}

DayPart dayPartOf(DateTime time) {
  final h = time.hour;
  if (h >= 5 && h < 11) return DayPart.morning;
  if (h >= 11 && h < 17) return DayPart.noon;
  if (h >= 17 && h < 21) return DayPart.evening;
  return DayPart.night;
}

/// "저녁 7:30"처럼 시간대 + 12시간제 시각.
String formatDayPartTime(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '${dayPartOf(time).label} $hour:${time.minute.toString().padLeft(2, '0')}';
}

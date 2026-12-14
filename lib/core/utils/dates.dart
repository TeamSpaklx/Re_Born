// 날짜 계산 도우미. 시간대는 기기 기준이고 "하루"는 자정에서 자정까지다.

/// 시각을 뺀 그날(자정).
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// [from]에서 [to]까지 달력 날짜로 며칠 차이인지(to가 나중이면 양수).
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// [day]가 속한 주(월~일)가 몇 월 몇째 주인지. 두 달에 걸친 주는 목요일이 있는 달의 주로 센다(ISO 주 방식).
/// 예: 2026-11-29(일) → 11월 4째 주, 2026-12-01(화) → 12월 1째 주.
({int month, int week}) weekOfMonth(DateTime day) {
  final d = dateOnly(day);
  final thursday = DateTime(d.year, d.month, d.day - d.weekday + 4);
  return (month: thursday.month, week: (thursday.day - 1) ~/ 7 + 1);
}

/// 1 → "첫째", 2 → "둘째" … 5 → "다섯째".
String koreanOrdinal(int n) => const ['첫째', '둘째', '셋째', '넷째', '다섯째'][n - 1];

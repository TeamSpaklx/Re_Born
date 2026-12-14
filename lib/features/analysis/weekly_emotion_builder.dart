import '../../core/utils/dates.dart';
import '../entries/models/entry.dart';
import '../home/models/weekly_emotion_flow.dart';

/// 홈의 "이번 주 감정 흐름"을 만든다. 순수 함수.
/// 이번 주(월~일)의 요일별 기록 점수 평균을 `(평균 + 5) / 10`(0~1)으로 바꿔 막대 값으로 쓴다.
/// 이 값의 정의는 **임시(팀 확인 필요)**이다(docs/DESIGN_SPEC_CHECK.md 질문 1·3).
WeeklyEmotionFlow buildWeeklyEmotion(List<Entry> entries, DateTime today) {
  final base = dateOnly(today);
  final monday = base.subtract(Duration(days: base.weekday - 1));

  final week = weekOfMonth(base);
  final days = <double?>[];
  for (var i = 0; i < 7; i++) {
    final day = DateTime(monday.year, monday.month, monday.day + i);
    final scores = [
      for (final e in entries)
        if (dateOnly(e.createdAt) == day) e.score,
    ];
    days.add(
      scores.isEmpty
          ? null
          : (scores.reduce((a, b) => a + b) / scores.length + 5) / 10,
    );
  }

  final recorded = [
    for (var i = 0; i < 7; i++)
      if (days[i] != null) i,
  ];
  if (recorded.isEmpty) {
    return WeeklyEmotionFlow(
      month: week.month,
      weekOfMonth: week.week,
      days: days,
      summary: '이번 주 기록이 쌓이면 흐름을 보여 드려요.',
      todayIndex: base.weekday - 1,
    );
  }

  var peak = recorded.first;
  for (final i in recorded) {
    if (days[i]! > days[peak]!) peak = i;
  }
  final peakValue = days[peak]!;
  final emoji = peakValue >= 0.67
      ? '😁'
      : peakValue >= 0.4
      ? '🙂'
      : '😢';

  final text = weeklyCaption(days);
  return WeeklyEmotionFlow(
    month: week.month,
    weekOfMonth: week.week,
    days: days,
    peakIndex: peak,
    peakEmoji: emoji,
    summary: text.summary,
    summaryEmphasis: text.emphasis,
    detail: text.detail,
    todayIndex: base.weekday - 1,
  );
}

/// 이번 주 설명 두 줄(순수 함수). [days]는 월~일 막대 값 `(평균 점수 + 5) / 10`, 기록 없는 날은 null.
/// - 첫 줄 [summary]: 주 초(기록한 날의 앞 절반)와 주 후반(뒤 절반)의 평균 점수 차이. 0.5점 미만이면 "비슷한 마음".
///   [emphasis]는 그 안에서 굵게·밑줄로 강조할 부분.
/// - 둘째 줄 [detail]: 가장 좋았던 날과 가장 힘들었던 날(같은 값이면 앞 요일). 가장 높은 날도
///   0 이하면 "가장 좋았고" 대신 "그나마 덜 힘들었고".
/// 기록이 하루뿐이면 그날과 "하루 더 쓰면 흐름을 보여 드려요", 없으면 안내 한 줄.
({String summary, String? emphasis, String? detail}) weeklyCaption(
  List<double?> days,
) {
  const names = ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'];
  final recorded = [
    for (var i = 0; i < days.length; i++)
      if (days[i] != null) i,
  ];
  if (recorded.isEmpty) {
    return (summary: '이번 주 기록이 쌓이면 흐름을 보여 드려요.', emphasis: null, detail: null);
  }
  if (recorded.length == 1) {
    return (
      summary: '이번 주는 ${names[recorded.first]}에 기록했어요.',
      emphasis: null,
      detail: '하루 더 쓰면 흐름을 보여 드려요.',
    );
  }
  // 막대 값(0~1)을 점수(−5~+5)로 되돌린다.
  double score(int i) => days[i]! * 10 - 5;
  final half = recorded.length ~/ 2;
  double avg(Iterable<int> idx) =>
      idx.map(score).reduce((a, b) => a + b) / idx.length;
  final diff =
      avg(recorded.skip(recorded.length - half)) - avg(recorded.take(half));
  final points = (diff.abs() * 10).round() / 10;

  final String summary;
  final String emphasis;
  if (points < 0.5) {
    summary = '주 초와 비슷한 마음이 이어지고 있어요.';
    emphasis = '비슷한 마음';
  } else {
    final change =
        '${points.toStringAsFixed(1)}점 ${diff > 0 ? '높아졌어요' : '낮아졌어요'}';
    summary = '주 초보다 평균 $change.';
    emphasis = change;
  }

  var best = recorded.first;
  var worst = recorded.first;
  for (final i in recorded) {
    if (score(i) > score(best)) best = i;
    if (score(i) < score(worst)) worst = i;
  }
  final detail = score(best) == score(worst)
      ? '기록한 날 모두 비슷한 마음이었어요.'
      // 가장 높은 날도 0 이하면 "좋았다"가 아니라 "덜 힘들었다".
      : score(best) > 0.05
      ? '${names[best]}이 가장 좋았고, ${names[worst]}이 가장 힘들었어요.'
      : '${names[best]}이 그나마 덜 힘들었고, ${names[worst]}이 가장 힘들었어요.';
  return (summary: summary, emphasis: emphasis, detail: detail);
}

import '../entries/models/emotion.dart';
import 'emotion_stats_builder.dart';
import 'score_series_builder.dart';
import 'weekday_pattern_builder.dart';

/// 분석 탭 하이라이트 문장(최대 3개). 일기가 없으면 빈 목록.
/// 순서: 추세 → 가장 자주 느낀 감정 → 기분이 가장 좋았던 요일(1주 제외, 모든 요일이
/// 0 이하면 "그나마 덜 힘들었어요") → 기록한 날 수.
List<String> buildHighlights({
  required ScoreSeries current,
  required ScoreSeries previous,
  required EmotionStats stats,
  required WeekdayPattern weekdays,
}) {
  if (stats.entryCount == 0) return const [];
  final out = <String>[];

  final trend = scoreTrend(current, previous);
  if (trend != null) {
    out.add(
      trend.abs() < 0.05
          ? '지난 기간과 평균 감정 수치가 비슷해요.'
          : '지난 기간보다 평균 감정 수치가 ${trend.abs().toStringAsFixed(1)}점 '
                '${trend > 0 ? '올랐어요' : '내려갔어요'}.',
    );
  }

  Emotion? top;
  for (final emotion in Emotion.values) {
    final n = stats.emotionCounts[emotion] ?? 0;
    if (n > 0 && (top == null || n > stats.emotionCounts[top]!)) top = emotion;
  }
  if (top != null) {
    final percent = (stats.emotionCounts[top]! * 100 / stats.entryCount)
        .round();
    out.add('가장 자주 느낀 감정은 ${top.label}${koreanCopula(top.label)}($percent%).');
  }

  if (weekdays.isMeaningful && stats.window.period != StatsPeriod.week) {
    var best = -1;
    for (var i = 0; i < 7; i++) {
      final v = weekdays.averages[i];
      if (v != null && (best < 0 || v > weekdays.averages[best]!)) best = i;
    }
    final day = WeekdayPattern.labels[best];
    // 가장 높은 요일도 0 이하면 "좋았다"가 아니라 "덜 힘들었다".
    out.add(
      weekdays.averages[best]! > 0
          ? '$day요일에 기분이 가장 좋았어요.'
          : '$day요일이 그나마 덜 힘들었어요.',
    );
  }

  if (out.length < 3) {
    out.add('${stats.window.dayCount}일 중 ${stats.daily.length}일 기록했어요.');
  }
  return out.take(3).toList();
}

/// 받침이 있으면 "이에요", 없으면 "예요".
String koreanCopula(String word) {
  final last = word.runes.last;
  final hasBatchim =
      last >= 0xAC00 && last <= 0xD7A3 && (last - 0xAC00) % 28 != 0;
  return hasBatchim ? '이에요' : '예요';
}

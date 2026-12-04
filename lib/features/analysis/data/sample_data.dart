import '../../../core/utils/dates.dart';
import '../../ai_comment/data/fake_ai_comment_service.dart';
import '../../entries/models/emotion.dart';
import '../../entries/models/entry.dart';
import '../../settings/models/app_settings.dart';
import '../../todos/models/todo.dart';
import '../emotion_analyzer.dart';

/// 백엔드가 붙기 전에 앱을 켜면 들어 있는 샘플 데이터.
/// 오늘은 아직 기록이 없어 홈이 "기록 전" 상태이고, 최근 5일 연속 기록(최장 20일)이 있다.
/// 모든 일기에는 가짜 AI 코멘트가 붙어 있다.
class SampleData {
  const SampleData({
    required this.settings,
    required this.entries,
    required this.todos,
  });

  final AppSettings settings;
  final List<Entry> entries;
  final List<Todo> todos;
}

SampleData buildSampleData(DateTime now) {
  final today = dateOnly(now);
  DateTime day(int daysAgo, [int hour = 21]) =>
      DateTime(today.year, today.month, today.day - daysAgo, hour);

  const settings = AppSettings(nickname: '규리');
  var entryCount = 0;
  Entry entry(
    int daysAgo,
    Emotion emotion,
    int intensity,
    String body,
    List<String> factors, [
    int hour = 21,
  ]) {
    entryCount++;
    final createdAt = day(daysAgo, hour);
    final analyzed = EmotionAnalyzer.analyze(
      body: body,
      emotion: emotion,
      intensity: intensity,
      now: createdAt,
    );
    final draft = Entry(
      id: 'e$entryCount',
      body: body,
      emotion: emotion,
      intensity: intensity,
      score: analyzed.score,
      createdAt: createdAt,
      factors: factors,
    );
    final feedback = FakeAiCommentService.compose(
      draft,
      tone: settings.commentTone,
      now: createdAt,
    );
    return draft.copyWith(
      analysisStatus: AnalysisStatus.done,
      analysis: analyzed.analysis.withFeedback(feedback),
    );
  }

  // (감정, 강도, 본문, 영향 요인, 시각)
  const older = [
    (Emotion.joy, 2, '친구들과 저녁을 먹으며 많이 웃었다. 행복한 하루였다.', ['친구', '음식'], 20),
    (Emotion.love, 3, '가족이 응원해 줘서 고마운 마음이 들었다.', ['가족'], 22),
    (Emotion.neutral, 1, '평소와 비슷한 하루. 조용히 할 일을 했다.', ['학교', '공부'], 16),
    (Emotion.excited, 3, '주말 여행 계획을 세우니 설레었다.', ['여행', '친구'], 21),
    (Emotion.anxiety, 2, '발표 준비가 덜 돼서 조금 걱정됐다.', ['학교', '공부'], 8),
  ];

  final entries = <Entry>[
    // 오래전(11~30일 전) 20일 연속.
    for (var d = 30; d >= 11; d--)
      entry(
        d,
        older[d % older.length].$1,
        older[d % older.length].$2,
        older[d % older.length].$3,
        older[d % older.length].$4,
        older[d % older.length].$5,
      ),
    entry(9, Emotion.love, 2, '도와준 친구에게 고마웠다.', ['친구']),
    // 최근 5일 연속: 지치고 서운한 날이 이어진다.
    entry(5, Emotion.sadness, 3, '답장을 늦게 받아서 서운했다. 하루 종일 신경이 쓰였다.', [
      '친구',
      'SNS',
    ], 23),
    entry(4, Emotion.joy, 2, '점심을 맛있게 먹어서 기뻤다.', ['음식'], 13),
    entry(3, Emotion.neutral, 1, '조용히 산책을 하며 마음이 평온했다.', ['운동', '휴식'], 18),
    entry(2, Emotion.anxiety, 4, '시험이 다가와서 불안하다. 집중이 잘 안 된다.', [
      '공부',
      '학교',
      '잠',
    ]),
    entry(1, Emotion.sadness, 3, '과제가 많아 지쳤다. 아무것도 하기 싫었다.', ['공부', '학교']),
  ];

  // 32일~1년 전: 9일 간격으로(31일 전은 비워 최장 연속 20일을 지킨다) 한 번씩(분석 탭 6개월·1년 그래프용). 최근 일기 뒤에 만들어
  // 기존 일기 id는 그대로다.
  const distant = [
    (Emotion.joy, 3, '오랜만에 좋아하는 노래를 들으며 걸었다.', ['휴식', '운동']),
    (Emotion.sadness, 2, '친구와 다퉈서 마음이 무거웠다.', ['친구']),
    (Emotion.neutral, 1, '별일 없이 지나간 하루였다.', ['학교']),
    (Emotion.anger, 3, '약속이 갑자기 취소돼서 화가 났다.', ['친구', 'SNS']),
    (Emotion.anxiety, 3, '성적이 나올 날이라 계속 긴장됐다.', ['공부', '학교']),
    (Emotion.love, 2, '가족과 함께 저녁을 먹어서 따뜻했다.', ['가족', '음식']),
    (Emotion.excited, 4, '새 취미를 시작해서 신났다.', ['취미']),
  ];
  final distantEntries = [
    for (var k = 0; k <= 36; k++)
      entry(
        32 + 9 * k,
        distant[k % distant.length].$1,
        1 + k % 5,
        distant[k % distant.length].$3,
        distant[k % distant.length].$4,
        20,
      ),
  ];

  return SampleData(
    settings: settings,
    entries: [...distantEntries, ...entries],
    todos: [
      // 이틀 전 일기의 AI 제안 하나를 담아 둔 상태.
      Todo(
        id: 't1',
        title: entries[entries.length - 2].feedback!.suggestions.first,
        source: TodoSource.suggestion,
        entryId: entries[entries.length - 2].id,
        createdAt: day(2),
      ),
      Todo(
        id: 't2',
        title: '이번 주 일기 3번 쓰기',
        done: true,
        doneAt: day(1),
        createdAt: day(3),
      ),
    ],
  );
}

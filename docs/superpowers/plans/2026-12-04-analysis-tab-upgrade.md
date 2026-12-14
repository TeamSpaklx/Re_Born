# 분석 탭 개선 (기간 4종 · 막대 그래프 · 하이라이트) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 분석 탭을 애플 건강 앱처럼 "기간을 고르고, 큰 숫자로 요약을 보고, 막대를 눌러 하루씩 살펴보고, 하이라이트 문장으로 의미를 읽는" 화면으로 바꾼다.

**Architecture:** 통계는 전부 `lib/features/analysis/`의 순수 Dart 함수(기간 창 `StatsWindow` → 막대 묶음 `ScoreSeries` → 요일 패턴 → 하이라이트 문장)로 만들고 단위 테스트를 붙인다(AGENTS.md: F-09 통계는 UI와 분리). 화면은 새 공용 위젯 `ScoreBarChart`(패키지 없이 `CustomPaint`)와 기간 이동 머리글을 써서 `analysis_screen.dart`를 다시 짠다. 기존 감정 분포·영향 요인·감정 강도·AI 코멘트 카드는 그대로 두고 기간 창만 공유한다.

**Tech Stack:** Flutter, Riverpod, `CustomPaint`(차트 패키지 없음 — TECH_STACK.md 74행 방침 유지), `AppHaptics.selection()`.

**Spec:** 사용자 요청(2026-12-04, 애플 건강 "운동하기 시간" 화면 비교) + `docs/SPEC.md` F-09, `docs/FRONTEND.md` 30행 분석 탭.

## 그래프를 무엇으로 쓸까 (결정)

- **메인 그래프: 0 기준 위아래 막대(diverging bar).** 지금 곡선은 기록 없는 날 사이를 부드럽게 이어 "없던 값"을 그려 낸다. 막대는 기록 있는 날만 그려서 정직하고, 애플 건강처럼 막대 하나를 눌러 그날 값을 보기 쉽다. 플러스(좋은 날)는 위로 `brand` 핑크, 마이너스(힘든 날)는 아래로 새 토큰 `chartNegative`(차분한 파랑 회색), 기간 평균은 점선 가로줄.
- **막대 단위:** 1주·1달 = 하루, 6개월 = 주(7일), 1년 = 달.
- **요일별 패턴: 같은 막대 그래프를 작게(7개).** "월요일마다 힘들다" 같은 반복을 보여 준다. 1달 이상에서만.
- **감정 분포:** 지금 가로 비율 막대 유지(비율 비교엔 이게 가장 읽기 쉬움).
- **추세:** 그래프 대신 한 줄 숫자("지난 기간보다 +0.8"), 비교할 기록이 없으면 "계산할 수 없음"(애플 건강과 같은 처리).

## Global Constraints

- 색·글자·모서리·간격은 `context.colors`, `AppTextStyles`, `AppRadii`, `AppSpacing`만. 화면 코드에 `Color(0x…)`·글자 크기 직접 금지.
- 머티리얼 위젯 직접 사용 금지 → `Pressable`, `SegmentedControl`, `AppTextButton` 등 `lib/shared/widgets/` 사용.
- 새 패키지 추가 금지(차트도 직접 그림).
- 감정 점수 범위 −5~+5, 강도는 `IntensityLevel` 1~5단계만.
- 라이트/다크 둘 다: 새 색 토큰은 `AppColors`의 light·dark 둘 다에 값을 넣는다.
- 움직임 줄이기(`MediaQuery.disableAnimationsOf`)면 막대 자라는 애니메이션 없이 바로 그림.
- 문구: 한국어, 존댓말 "~요" 체, 숫자는 부호 포함(`+1.2`, `−1.6`은 기존 `signed` 규칙과 같게 하이픈 `-`).
- 커밋: `feat:`/`test:`/`docs:` + 한국어, AI 표기 없음. 브랜치 `feat/analysis-periods-charts`(기준 `origin/frontend-integration`).

## Review Focus

1. **기록이 전혀 없는 지난 기간으로 이동** — 빈 상태 카드가 뜨고 `<`/`>`는 계속 동작해야 한다(빈 상태에서 이동 버튼이 사라지면 갇힘). → Task 5 테스트 `빈 기간에서도 이전·다음으로 움직일 수 있다`.
2. **월말·윤년 경계(1년 단위 달 묶음)** — 2월 29일, 31일이 있는 달에서 막대가 빠지거나 겹치면 안 된다. → Task 1 테스트 `1년 창은 달력 달 12개`.
3. **하루에 일기 여러 개** — 막대 값은 그날 평균, 선택 시 "일기 n개"가 맞아야 한다. → Task 2 테스트 `같은 날 여러 일기는 평균`.
4. **모든 값이 0(무표정만)** — 막대 높이 0이어도 선택·접근성 라벨이 살아 있어야 하고 0으로 나누기 없음. → Task 4 테스트 `값이 0인 막대도 선택된다`.
5. **이번 기간 진행 중(오늘 이후 날짜)** — 1주 창이 오늘에서 끝나므로 미래 막대가 없어야 하고, 1년의 이번 달은 오늘까지만 센다. → Task 1 테스트 `창은 now를 넘지 않는다`.

---

## File Structure

- Create `lib/features/analysis/stats_window.dart` — `StatsPeriod`(4종으로 옮김), `StatsWindow`(기간+offset → 시작·끝·묶음 단위·표시 문구).
- Create `lib/features/analysis/score_series_builder.dart` — 막대 묶음과 평균·추세.
- Create `lib/features/analysis/weekday_pattern_builder.dart` — 요일별 평균.
- Create `lib/features/analysis/highlights_builder.dart` — 하이라이트 문장.
- Modify `lib/features/analysis/emotion_stats_builder.dart`, `factor_stats_builder.dart` — `(now, period)` 대신 `StatsWindow`를 받음(`StatsPeriod`는 stats_window.dart에서 re-export).
- Create `lib/shared/widgets/score_bar_chart.dart` — 위아래 막대 그래프(선택·평균선).
- Create `lib/features/analysis_tab/presentation/analysis_header.dart` — 기간 이동 + 큰 숫자 머리글.
- Modify `lib/features/analysis_tab/presentation/analysis_screen.dart` — 새 구성.
- Modify `lib/app/theme/app_colors.dart`, `app_text_styles.dart` — `chartNegative`, `statNumber`, `statUnit`.
- Modify `lib/features/analysis/data/sample_data.dart` — 31일~1년 전 일기 추가(시뮬레이터에서 6개월·1년이 비어 보이지 않게).
- Modify `docs/FRONTEND.md`(30행), `docs/DESIGN_SYSTEM.md`(컴포넌트 표·색 토큰) — 함께 갱신.

---

### Task 1: 기간 창 `StatsWindow` + 기간 4종

**Files:**
- Create: `lib/features/analysis/stats_window.dart`
- Modify: `lib/features/analysis/emotion_stats_builder.dart`, `lib/features/analysis/factor_stats_builder.dart`, 호출부 `analysis_screen.dart`
- Test: `test/features/analysis/stats_window_test.dart`, 기존 `analysis_screen_test.dart`·`factor_stats_builder_test.dart` 호출 수정

**Interfaces:**
- Produces:
  - `enum StatsPeriod { week('1주'), month('1달'), halfYear('6개월'), year('1년') }` — `label`.
  - `enum StatsBucketUnit { day, week, month }`
  - `class StatsWindow { DateTime start; DateTime end; StatsPeriod period; int offset; StatsBucketUnit unit; bool contains(DateTime t); List<DateTime> bucketStarts(); String rangeLabel; StatsWindow previous(); StatsWindow? next(); }` (`start`·`end`는 날짜만, 양끝 포함)
  - `factory StatsWindow.of(StatsPeriod period, DateTime now, {int offset = 0})`
  - `EmotionStats buildEmotionStats(List<Entry> entries, StatsWindow window)`
  - `FactorStats buildFactorStats(List<Entry> entries, StatsWindow window)`

창 규칙(offset 0 = 지금, 1 = 바로 전):
- week: 끝 = 오늘 − 7·offset, 시작 = 끝 − 6일. unit day(7개).
- month: 끝 = 오늘 − 30·offset, 시작 = 끝 − 29일. unit day(30개).
- halfYear: 끝 = 오늘 − 182·offset, 시작 = 끝 − 181일. unit week(26개, 시작일부터 7일씩).
- year: 이번 달 − 12·offset을 마지막 달로 하는 달력 달 12개. 시작 = 그 첫 달 1일, 끝 = 마지막 달 말일과 오늘 중 이른 날. unit month(12개).
- `rangeLabel`: 같은 해면 `2026년 11월 28일~12월 4일`, 해가 다르면 `2025년 12월 5일~2026년 1월 3일`, year는 `2025년 12월~2026년 11월`.
- `next()`는 offset 0이면 null.

- [ ] **Step 1: 실패하는 테스트 작성** (`now = DateTime(2026, 12, 4, 12)`)

```dart
test('1주 창은 오늘 포함 7일', () {
  final w = StatsWindow.of(StatsPeriod.week, now);
  expect(w.start, DateTime(2026, 11, 28));
  expect(w.end, DateTime(2026, 12, 4));
  expect(w.bucketStarts(), hasLength(7));
  expect(w.rangeLabel, '2026년 11월 28일~12월 4일');
  expect(w.next(), isNull);
});
test('offset 1은 바로 전 7일', () {
  final w = StatsWindow.of(StatsPeriod.week, now, offset: 1);
  expect(w.end, DateTime(2026, 11, 27));
  expect(w.next()!.offset, 0);
});
test('6개월 창은 7일 묶음 26개', () {
  final w = StatsWindow.of(StatsPeriod.halfYear, now);
  expect(w.bucketStarts(), hasLength(26));
  expect(w.bucketStarts().first, w.start);
});
test('1년 창은 달력 달 12개', () {
  final w = StatsWindow.of(StatsPeriod.year, DateTime(2028, 2, 29));
  expect(w.start, DateTime(2027, 3, 1));
  expect(w.end, DateTime(2028, 2, 29));
  expect(w.bucketStarts().map((d) => d.month),
      [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 1, 2]);
  expect(w.rangeLabel, '2027년 3월~2028년 2월');
});
test('창은 now를 넘지 않는다', () {
  final w = StatsWindow.of(StatsPeriod.year, now);
  expect(w.end, DateTime(2026, 12, 4));
  expect(w.contains(DateTime(2026, 12, 5)), isFalse);
  expect(w.contains(DateTime(2026, 12, 4, 23, 59)), isTrue);
});
```

- [ ] **Step 2: 실행해 실패 확인** — `flutter test test/features/analysis/stats_window_test.dart` → 컴파일 실패(`StatsWindow` 없음).
- [ ] **Step 3: `stats_window.dart` 구현**, `StatsPeriod`를 여기로 옮기고 `emotion_stats_builder.dart`에서 `export 'stats_window.dart' show StatsPeriod, StatsWindow;`. 두 빌더의 기간 필터를 `window.contains(e.createdAt)`로 바꾸고 `EmotionStats.period` 대신 `window` 필드.
- [ ] **Step 4: 기존 테스트 호출부를 `StatsWindow.of(StatsPeriod.week, fixedNow)`로 바꾸고 전부 실행** — `flutter test test/features/analysis test/features/analysis_tab` → PASS.
- [ ] **Step 5: 커밋** — `git commit -m "feat: 분석 기간 창과 6개월·1년 기간 추가"`

---

### Task 2: 막대 묶음 `ScoreSeries` + 추세

**Files:**
- Create: `lib/features/analysis/score_series_builder.dart`
- Test: `test/features/analysis/score_series_builder_test.dart`

**Interfaces:**
- Consumes: `StatsWindow` (Task 1)
- Produces:
  - `class ScoreBucket { DateTime start; DateTime end; int count; double? average; }` (일기 없으면 `count 0`, `average null`)
  - `class ScoreSeries { StatsWindow window; List<ScoreBucket> buckets; int entryCount; double? average; }` — `average`는 **일기 하나하나의 점수 평균**(막대 평균의 평균 아님).
  - `ScoreSeries buildScoreSeries(List<Entry> entries, StatsWindow window)`
  - `double? scoreTrend(ScoreSeries current, ScoreSeries previous)` — 둘 다 평균이 있으면 `current − previous`, 아니면 null.

- [ ] **Step 1: 실패하는 테스트**

```dart
test('같은 날 여러 일기는 평균', () {
  // 12/4에 +4, −2 → 막대 +1.0, count 2
  final s = buildScoreSeries([e(day: 4, score: 4), e(day: 4, score: -2)],
      StatsWindow.of(StatsPeriod.week, now));
  expect(s.buckets.last.average, 1.0);
  expect(s.buckets.last.count, 2);
  expect(s.buckets.first.average, isNull);
  expect(s.buckets, hasLength(7));
});
test('기간 평균은 일기 단위', () {
  // 12/1: +4 한 개, 12/4: −2 두 개 → (4−2−2)/3 = 0.0
  ...
  expect(s.average, closeTo(0.0, 1e-9));
});
test('1년은 달별 묶음', () { /* 2026-03-15 일기가 3월 막대에 들어간다 */ });
test('추세: 지난 기간 대비 차이, 한쪽이 비면 null', () {
  expect(scoreTrend(cur /*avg −1.6*/, prev /*avg −2.4*/), closeTo(0.8, 1e-9));
  expect(scoreTrend(cur, empty), isNull);
});
```

- [ ] **Step 2: 실행해 실패 확인** — `flutter test test/features/analysis/score_series_builder_test.dart` → FAIL.
- [ ] **Step 3: 구현** — `window.bucketStarts()`로 빈 묶음을 먼저 만들고, 각 일기를 `createdAt`이 들어가는 묶음에 넣는다(묶음 끝 = 다음 묶음 시작 − 1일, 마지막은 `window.end`).
- [ ] **Step 4: 실행해 PASS 확인.**
- [ ] **Step 5: 커밋** — `feat: 분석 막대 묶음과 추세 계산 추가`

---

### Task 3: 요일 패턴 + 하이라이트 문장

**Files:**
- Create: `lib/features/analysis/weekday_pattern_builder.dart`, `lib/features/analysis/highlights_builder.dart`
- Test: `test/features/analysis/weekday_pattern_builder_test.dart`, `test/features/analysis/highlights_builder_test.dart`

**Interfaces:**
- Consumes: `StatsWindow`, `ScoreSeries`, `scoreTrend`, `EmotionStats`
- Produces:
  - `class WeekdayPattern { List<double?> averages; List<int> counts; }` — 인덱스 0 = 월요일 … 6 = 일요일. `bool get isMeaningful` = 기록 있는 요일 3개 이상.
  - `WeekdayPattern buildWeekdayPattern(List<Entry> entries, StatsWindow window)`
  - `List<String> buildHighlights({required ScoreSeries current, required ScoreSeries previous, required EmotionStats stats, required WeekdayPattern weekdays})` — 최대 3개, 아래 순서로 조건 맞는 것만.

하이라이트 문구(정확히 이대로, `{}`는 값; 평균은 소수 1자리, 부호 포함):
1. 추세 있음: `지난 기간보다 평균 감정 수치가 {abs}점 {올랐어요|내려갔어요}.` (차이 절댓값 < 0.1이면 `지난 기간과 평균 감정 수치가 비슷해요.`)
2. 감정 1종 이상: `가장 자주 느낀 감정은 {감정}이에요({n}%).` (받침 없으면 `예요` — `Emotion.label` 끝 글자 받침으로 판단)
3. `weekdays.isMeaningful`이고 period ≠ week: `{요일}요일에 기분이 가장 좋았어요.` (평균이 가장 높은 요일, 같으면 앞 요일)
4. 위가 3개 안 되면: `{기간 일수}일 중 {기록한 날 수}일 기록했어요.` (1년·6개월은 `window.start~end` 날짜 수)

- [ ] **Step 1: 실패하는 테스트** — 요일: `12/1(화) +4, 12/8(화) +2, 12/3(목) −3, 12/5(토) 0` → `averages[1] == 3.0`, `averages[3] == -3.0`, `averages[0] == null`, `isMeaningful == true`. 하이라이트: 위 4개 규칙 각각 한 테스트(`'지난 기간보다 평균 감정 수치가 0.8점 올랐어요.'`, `'가장 자주 느낀 감정은 슬픔이에요(40%).'`, 받침 없는 감정 라벨이면 `예요`로 끝남, 1주에서는 요일 문장이 없음, 결과는 최대 3개).
- [ ] **Step 2: 실행해 실패 확인.**
- [ ] **Step 3: 구현.**
- [ ] **Step 4: 실행해 PASS 확인.**
- [ ] **Step 5: 커밋** — `feat: 요일별 감정 패턴과 분석 하이라이트 추가`

---

### Task 4: `ScoreBarChart` 위젯 + 색·글자 토큰

**Files:**
- Create: `lib/shared/widgets/score_bar_chart.dart`
- Modify: `lib/app/theme/app_colors.dart`(`chartNegative`: light `#8FA3BF`, dark `#6F84A3`, 추정), `lib/app/theme/app_text_styles.dart`(`statNumber = _style(34, _bold, -0.85, lineHeight: 40)`, `statUnit = _style(16, _semiBold, -0.4)`), `lib/shared/dev/design_gallery_screen.dart`(예시 한 개)
- Test: `test/shared/widgets/score_bar_chart_test.dart`

**Interfaces:**
- Produces:
  - `class ScoreBar { String label; double? value; String semanticLabel; }` — `label`은 x축 글자(빈 문자열이면 안 적음), `value` null이면 막대 없음.
  - `ScoreBarChart({Key? key, required List<ScoreBar> bars, double? average, int? selectedIndex, ValueChanged<int?>? onSelect, double height = 180, double min = -5, double max = 5})`
  - 막대 키: `Key('score-bar-$i')` (값 있는 막대만 그려지지만 히트 영역은 모든 칸).

그리기·동작:
- 0 기준선 실선 `gridLine`, ±5 가는 선, 왼쪽 축 글자 `+5 / 0 / −5`(지금 곡선 그래프와 같은 위치·스타일).
- 막대 폭 = 칸 폭 × 0.56(최소 3, 최대 24), 끝 모서리 둥글게(바깥쪽만 `AppRadii` 작은 값). 양수 `brand`, 음수 `chartNegative`, 0은 높이 2 막대 `iconMuted`.
- `average`가 있으면 점선 가로줄 `textSecondary` 50%.
- 누르기/가로 드래그: 손가락 아래 칸을 `onSelect(i)`로 알림(값 없는 칸은 무시). 같은 칸 다시 누르면 `onSelect(null)`. 선택이 바뀔 때마다 `AppHaptics.selection()`. 선택 중엔 다른 막대 불투명도 0.35.
- 처음 나타날 때 막대가 0에서 자람: 350ms, `AppMotion` 기존 곡선. 움직임 줄이기면 즉시.
- 접근성: 칸마다 `Semantics(label: semanticLabel, button: true, selected: …)`.

- [ ] **Step 1: 실패하는 테스트** — `값 없는 칸은 누를 수 없다`(null 칸 탭 → onSelect 호출 없음), `누르면 onSelect(i), 다시 누르면 null`, `값이 0인 막대도 선택된다`, `가로로 끌면 지나간 칸이 차례로 선택된다`(onSelect 기록 `[0,1,2]`), `움직임 줄이기면 첫 프레임에 다 그려짐`(pump 1회 후 painter의 progress == 1).
- [ ] **Step 2: 실행해 실패 확인.**
- [ ] **Step 3: 토큰 추가 + 위젯 구현.**
- [ ] **Step 4: `flutter test test/shared/widgets/score_bar_chart_test.dart` PASS, `flutter analyze` 새 경고 0.**
- [ ] **Step 5: 커밋** — `feat: 감정 수치 위아래 막대 그래프 위젯 추가`

---

### Task 5: 분석 화면 다시 짜기

**Files:**
- Create: `lib/features/analysis_tab/presentation/analysis_header.dart`
- Modify: `lib/features/analysis_tab/presentation/analysis_screen.dart`
- Test: `test/features/analysis_tab/analysis_screen_test.dart`

**Interfaces:**
- Consumes: Task 1–4 전부.
- Produces: `AnalysisHeader({required StatsWindow window, required ScoreSeries series, int? selected, required VoidCallback onPrevious, VoidCallback? onNext})`

화면 순서(위→아래):
1. `SegmentedControl` 4칸(1주·1달·6개월·1년). 바꾸면 offset 0, 선택 해제.
2. 그래프 카드 `Key('emotion-score-card')`:
   - 머리글: 선택 없음 → 작은 글 `평균`, 큰 숫자 `statNumber` + `점`(`statUnit`), 아래 `window.rangeLabel`. 선택 있음 → 작은 글은 그 막대 날짜(day: `11월 30일 (일)`, week: `11월 24일~30일`, month: `2026년 11월`), 큰 숫자 = 막대 값, 오른쪽 작은 글 `일기 n개`. 기록 없으면 큰 숫자 자리 `기록 없음`.
   - 날짜 오른쪽에 `<` `>` (`Pressable` + Iconsax `arrow-left`/`arrow-right-1`, 44×44 히트), `>`는 offset 0이면 흐리게·비활성. 키 `analysis-prev`, `analysis-next`.
   - `ScoreBarChart`(`Key('emotion-score-chart')`). x축 글자: week = `월화수목금토일` 한 글자, month = 1·8·15·22·29번째 칸에 `M/d`, halfYear = 각 달의 첫 묶음에 `n월`, year = `1`~`12`.
   - 그 아래 한 줄 `추세`(왼쪽) / `+0.8` 또는 `계산할 수 없음`(오른쪽) — `Key('analysis-trend')`.
3. 하이라이트 카드 `Key('analysis-highlights')`: 제목 `하이라이트`, 문장 목록(`body`, 줄 사이 8).
4. 요일 패턴 카드 `Key('weekday-pattern')`: `weekdays.isMeaningful`이고 기간 ≠ 1주일 때만. 제목 `요일별 감정`, 캡션 `요일마다 평균 감정 수치예요.`, `ScoreBarChart(height: 120)` 선택 없음.
5. 기존 감정 분포 · 무엇이 마음을 움직였나요 · 감정 강도 · 최근 AI 코멘트(같은 `window`로).

상태: `_period`, `_offset`, `_selected`. 기간 이동 시 `_selected = null`. 일기 0개인 창이면 그래프 카드는 머리글·이동 버튼까지 그리고 아래에 기존 `EmptyState`(버튼 포함)를 붙인다 — 이동 버튼이 사라지지 않게.

- [ ] **Step 1: 실패하는 위젯 테스트**(기존 파일에 추가, `fixedNow` 고정 시계, 샘플 데이터)
  - `기간 4개가 보이고 6개월을 누르면 막대 26칸` — `find.byKey(Key('score-bar-25'))` 있음.
  - `막대를 누르면 머리글이 그날 값으로 바뀐다` — 어제 막대 탭 → `'-3'`·`'일기 1개'` 보임, 다시 탭 → `'평균'`.
  - `이전 버튼으로 지난 주, 다음 버튼은 지금 주에서 비활성` — prev 탭 후 rangeLabel이 바뀜, next 탭하면 원래로.
  - `빈 기간에서도 이전·다음으로 움직일 수 있다` — 1주에서 prev를 10번 → `'이 기간에 쓴 일기가 없어요'`와 `analysis-next`가 함께 보임.
  - `하이라이트와 추세가 보인다` — `analysis-highlights` 안에 `'가장 자주 느낀 감정은'` 포함 텍스트.
  - `1주에서는 요일별 감정 카드가 없고 1달에서는 있다`.
- [ ] **Step 2: 실행해 실패 확인.**
- [ ] **Step 3: `AnalysisHeader`와 화면 구현.** 기존 `EmotionLineChart`는 디자인 갤러리에서만 쓰이게 되지만 이번엔 지우지 않는다.
- [ ] **Step 4: `flutter test` 전체 PASS, `flutter analyze` 새 에러·경고 0.**
- [ ] **Step 5: 커밋** — `feat: 분석 탭 기간 이동·막대 그래프·하이라이트 적용`

---

### Task 6: 샘플 데이터 1년치 + 문서 + 시뮬레이터 확인

**Files:**
- Modify: `lib/features/analysis/data/sample_data.dart`, `docs/FRONTEND.md`(30행), `docs/DESIGN_SYSTEM.md`(301행 근처 컴포넌트 표, 색 토큰 표)
- Test: 기존 전체

- [ ] **Step 1: 샘플에 31~360일 전 일기 약 40개 추가** — 결정적(랜덤 없음): 9일 간격으로 `daysAgo = 31 + 9k`(k=0..36), 감정은 `Emotion.values[k % 7]`, 강도 `1 + k % 5`, 요인은 기존 샘플 요인 이름을 돌려 쓰기, 시각 `20시`. 30일 안쪽은 건드리지 않아 기존 1주·1달 테스트 수치가 그대로다.
- [ ] **Step 2: `flutter test` 전체** — 샘플 전체 개수를 세는 테스트가 깨지면 그 기대값만 새 개수로 고친다(다른 수치 변경 금지). PASS 확인.
- [ ] **Step 3: 문서 갱신** — FRONTEND.md 30행: `기간(1주·1달·6개월·1년)+이전·다음 이동, 감정 수치 위아래 막대(하루/주/달 평균, 누르면 그 막대 값), 추세, 하이라이트, 요일별 감정, 감정 분포, 영향 요인, 강도 분포, 최근 AI 코멘트 (F-09)`. DESIGN_SYSTEM.md: `ScoreBarChart` 행 추가, `chartNegative`·`statNumber`·`statUnit` 추정 값 표시.
- [ ] **Step 4: 커밋·푸시** — `docs: 분석 탭 개선 문서 반영` 후 `git push -u origin feat/analysis-periods-charts`.
- [ ] **Step 5: 시뮬레이터** — `flutter build ios --simulator --debug` → iPhone 17에 설치·실행 → 분석 탭에서 1주/1달/6개월/1년, 막대 탭, `<` 이동을 스크린샷으로 확인.

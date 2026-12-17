# 홈 화면 디자인 명세 (Figma 값)

홈 화면을 Figma에서 읽은 값(좌표·크기·에셋)을 정리한 문서입니다. **리본 전체의 규칙(색 역할·글자·간격·모션·컴포넌트·화면 패턴)은 [DESIGN_SYSTEM.md](./DESIGN_SYSTEM.md)에 있고**, 이 문서는 그 규칙을 홈에 적용한 결과의 정확한 수치입니다.
코드로 옮긴 값은 `lib/app/theme/`에 있으며, 화면 코드는 그 상수만 사용합니다 ([AGENTS.md](../AGENTS.md) UI 규칙).

- 출처 표시: **Figma** = Figma 노드에서 읽은 값, **추정** = Figma에 없어서 정한 값(확인 필요)
- **2026-11-17 홈 리디자인(`8805:1043`)**에서 화면 배경이 `#F2F2F4`로 바뀌었습니다. 기존 홈의 카드, 타이포, 배치, 에셋은 그대로 유지하고, 이 프레임에 표시된 색을 공통 디자인 시스템에 반영합니다. 이전 안의 기록 카드(Before)는 흰 카드 + 여우원숭이 일러스트(높이 268), 카드 테두리 없음, 그래프 막대 색 3단계입니다. After(`466:2704`)는 아직 핑크 카드라 확인이 필요합니다.
- Figma: [홈 리디자인 프레임](https://www.figma.com/design/W8guqOac0W71P3l7e23ZsN/%E1%84%85%E1%85%B5%E1%84%87%E1%85%A9%E1%86%ABRe_born-%E1%84%83%E1%85%B5%E1%84%8C%E1%85%A1%E1%84%8B%E1%85%B5%E1%86%AB?node-id=8805-1043) (`8805:1043`), [홈 화면 섹션](https://www.figma.com/design/W8guqOac0W71P3l7e23ZsN/%E1%84%85%E1%85%B5%E1%84%87%E1%85%A9%E1%86%ABRe_born-%E1%84%83%E1%85%B5%E1%84%8C%E1%85%A1%E1%84%8B%E1%85%B5%E1%86%AB?node-id=654-827) (섹션 `654:827`). 2026-10-21에 디자인이 새 Figma 파일로 옮겨지면서 색과 탭 바 "전체" 아이콘이 바뀌었습니다(노드 ID는 그대로, 이전 파일 `PJNOc5b1S7pmmtoObtP9mw`).

| 노드 | ID | 스크린샷 |
|---|---|---|
| 홈 Home[Before] **최신 안** (402×1270, 파일 `PJNOc5b1S7pmmtoObtP9mw`) | `736:213` (2026-10-24, 사용자가 직접 디자인) | [design/home_before.png](./design/home_before.png) |
| 홈 Home[Before] 수정안 (402×1205, 파일 `W8guq…`) | `8632:1470` | [design/home_before_v2.png](./design/home_before_v2.png) |
| 홈 Home[Before] 이전 안 | `282:160` | [design/home_before_v1.png](./design/home_before_v1.png) |
| 홈 Home[After] (402×1407) | `466:2704` | [design/home_after.png](./design/home_after.png) |
| ButtonNavigator[Liquid Glass] (4개 상태) | `289:1158` | [design/bottom_nav.png](./design/bottom_nav.png) |

## 0. 결정 사항과 전제

- **디자인이 있는 화면은 홈뿐입니다.** 분석·기록·마이 탭은 디자인이 없어서 흰 배경의 빈 화면으로 둡니다. 홈만 Figma와 100% 일치를 목표로 합니다.
- **하단 탭 4개:** 홈 / 분석 / 기록 / 마이 (Figma `ButtonNavigator` 749:1100은 홈/관계/기록/마이였고, 2026-11-28 회의로 관계 자리를 분석으로 바꿨음. 2026-11-29 Figma `913:482`에 분석 탭(아이콘 `chart-square`)이 반영됨. 같은 날 투데이/전체에서 홈/마이로도 바꿈. 코드의 라우트·화면 이름은 그대로 today·all). (예전 메모: Figma 컴포넌트의 상태 이름은 홈/관계/기록/마이이지만 화면에 보이는 글자는 투데이/관계/기록/전체입니다.)
- **고정 규칙:** 글자 크기 배율 1.0(시스템 글자 크기 설정 무시), 세로 방향만. 라이트/다크는 설정의 화면 모드(기기 설정 / 라이트 / 다크)로 고르고(DESIGN_SYSTEM 1.8절), 색은 `context.colors`로만 읽습니다.
- **화면 크기:** 디자인 기준은 402×874(iPhone 16 Pro)입니다. 좌우 여백 24를 고정하고 카드가 남는 폭을 채웁니다(402에서 카드 폭 354).
- **세로 스크롤 화면입니다.** Figma 프레임이 874보다 길어서(Before 최신 안 1270, After 1407) 내용이 스크롤됩니다. 하단 탭 바는 화면 아래에 고정되어 있습니다.
- 최신 Before 프레임 높이는 1270(마지막 카드 끝 1140 + 아래 130)이지만, 구현은 다른 탭과 같은 아래 여백 148(`scrollBottomPadding`)을 유지해 스크롤 끝이 1288입니다(차이 18, 확인 필요).
- 상태바와 홈 인디케이터는 시스템 영역이라 구현하지 않습니다. 헤더(로고·알림)가 스크롤과 같이 움직이는지는 Figma에 없어서 **추정**으로 "같이 움직임"입니다.
- 샘플 글자(규리님, 지민, 9월 13일 목요일 등)는 가짜 데이터 예시입니다.

## 1~3. 색·글자·모서리·간격

색(`AppColors`), 글자(`AppTextStyles`), 모서리·간격·그림자·모션 토큰은 **[DESIGN_SYSTEM.md](./DESIGN_SYSTEM.md) 1~5장**으로 옮겼습니다(역할별로 정리하고 홈 밖 화면에도 같은 규칙을 씁니다). 홈에서 쓰는 그래프 전용 글자 스타일은 아래와 같습니다.

| 스타일 | 크기 / 굵기 | 자간 | 줄 높이 | 쓰이는 곳 | 색 |
|---|---|---|---|---|---|
| `graphTitle` | 14 SemiBold | −0.35 | 기본 | "이번 주 감정 흐름" | textBlack |
| `weekday` | 14 Medium | −0.35 | 기본 | 월~일 | textStrong |
| `seeAll` | 12 Medium | −0.3 | 기본 | "전체 보기" | textSecondary |
| `chipLabel` | 12 SemiBold | −0.3 | 32 | "친구" | textSecondary |
| `graphMonth` | 12 Regular | −0.3 | 기본 | "✦ 9월" | textStrong |
| `graphCaption` | 12 Regular | −0.12 | 기본 | "긍정적인 감정이 … 하고 있어요." | textGraphCaption |
| `graphCaptionEmphasis` | 12 SemiBold + 밑줄 | −0.12 | 기본 | "조금씩 증가" | textGraphCaption |
| `attendanceTitle` | 20 SemiBold | −0.5 | 기본 | "출석 체크" | textBlack |
| `recordCardTitleAfter` | 18 Bold | −0.45 | 24 | "오늘도 기록 완료! …" (숫자 6만 brand) | textBlack |
| `graphEmoji` | 22 Regular | −0.22 | 기본 | (최신 안에서 숨겨져 지금은 안 씀) | emoji |

참고: Figma에서 "✦ 9월"에는 `CTGR`, `wdth` 가변 폰트 설정이 있지만 Flutter에서는 무시될 수 있습니다(추정, 확인 필요). 이모지는 플랫폼 기본 폰트라 Figma와 모양이 다를 수 있습니다.

**배경:** 최신 리디자인 화면 배경은 `#F2F2F4`입니다. 상단 핑크 그라디언트는 없습니다. **2026-11-29 사용자 요청으로 상단 바의 블러를 뺐고**, 상단 바는 화면 배경색(`background`)을 그대로 깝니다(Figma의 흰색 10% 덮개 + 블러와 다름). 탭 화면(`TabPageScaffold`) 제목 바도 같습니다.

홈 레이아웃 치수(`HomeLayout`, `GraphLayout`, `AttendanceLayout`, `BottomNavTokens`)는 4~5장에 있습니다.

## 4. 홈 화면 레이아웃

아래 y는 Figma 프레임(Before) 기준 위쪽 좌표입니다. 코드에서는 세로로 쌓고 간격으로 배치하며, 이 좌표로 결과를 대조합니다.

### 4.1 위에서 아래 순서 (Before)

| 요소 | y | 높이 | 위 요소와의 간격 |
|---|---|---|---|
| 헤더 (상태바 62 아래 행): 로고 `169×42` @x24, 알림 `44` @x334 | 62(행) | 62 | — |
| 날짜 (14 Regular) | 128 | 17 | |
| 인사말 (2줄, 줄 32) | 149 | 64 | 날짜와 4 |
| 기록 카드 (Before 최신 안, 일러스트 포함) | 237 | **268** | 인사말과 24 |
| ~~"최근 관계 신호" 제목~~ | 527 | 32 | **2026-11-28 삭제.** 아래 신호 카드·"전체 보기"도 함께 없앴고, 그래프부터는 170(32+12+104+22)만큼 위로 당겨짐(`recordCardToGraph` 22) |
| "전체 보기 >" (x 오른쪽 끝 378) | 536 | 14 | |
| 신호 카드 | 571 | 104 | 제목과 12 |
| 감정 그래프 카드 | 697 | 180 | 신호 카드와 22 |
| "오늘 해볼까요? >" 제목 | 904 | 32 | 그래프 카드와 27 |
| 액션 카드 1 | 948 | 90 | 제목과 12 |
| 액션 카드 2 | 1050 | 90 | 카드 사이 12 |
| 하단 탭 바 | 프레임 아래에서 34 위 | 64 | 마지막 카드와 약 50 (스크롤 끝 여백) |

### 4.2 Before와 After의 차이

- **기록 카드만 다릅니다.** Before는 높이 **268**(안내문 + 여우원숭이 일러스트 + 버튼), After는 높이 399(아바타·완료 문구·버튼·출석 체크). 아래 섹션은 그만큼 밀립니다.
- 기록 카드 아래 간격은 Before·After 모두 22(`recordCardToGraph`)이고 바로 감정 그래프 카드가 옵니다(관계 신호 섹션 삭제, 2026-11-28).
- ⚠️ **디자인 불일치 (확인 필요):** "오늘 해볼까요?" 옆 `>` 화살표가 Before에만 있습니다. 액션 카드 오른쪽 원 색도 Before `#D0D0D0`, After `#EEE6E9`로 다릅니다. 앱은 Before 원(`radioCircle`)만 쓰고, After 원 파일은 쓰지 않아 지웠습니다.
- 샘플 아바타 사진 3장(After)은 더미 이미지라 에셋에 넣지 않았습니다. 인물 기능을 없앴으므로 캐릭터 아바타(`CharacterAvatar`) 하나만 보여 줍니다.
- **After 카드의 AI 코멘트(추정 디자인, Figma 없음):** 완료 문구와 버튼 사이에 회색 말풍선(`background`, 모서리 16, 안쪽 16×12)으로 "AI 코멘트"(caption, textSecondary) + 오늘 마지막 일기의 코멘트(body, 최대 2줄)를 넣습니다. 코멘트를 받는 중이면 "오늘 일기를 읽고 코멘트를 쓰고 있어요…". 출석 패널을 숨겨 둔 상태라 카드 높이는 내용에 맞춰 늘어납니다.

## 5. 컴포넌트

### 5.1 헤더
홈 인사말은 첫 표시와 당겨서 새로고침할 때 글자별로 블러가 걷히며 위로 올라온다. 새로고침은 직전과 다른 문구를 고르고, 일반 재빌드·탭 전환에는 반복하지 않는다. 글자별 400ms, 시작 간격 25ms, 이동 12, 블러 6은 추정값이며 `AppMotion`에 둔다. 동작 줄이기에서는 즉시 표시한다.

- **상단 바(`HomeTopBar`)는 화면 위에 고정**됩니다(사용자 요청 2026-10-22). 상태바 영역 + 헤더 행(62)이 스크롤하지 않고, 그 뒤로 지나가는 내용은 블러(`topBarBlurSigma` 10, 사용자 첨부 사진 기준 **추정**)로 흐려집니다. 수정안에서 핑크 그라디언트는 없고 흰색 10% 덮개(`topBarTint`)만 있습니다. 헤더의 로고를 누르면 화면 맨 위로 부드럽게 올라갑니다(0.5초, `HomeLayout.scrollToTopDuration`, **추정**). 블러가 날짜 글자를 번지게 해 헤더 바로 아래 옅은 회색 자국이 보이는 점은 확인 필요(블러를 빼면 사라지지만 스크롤 때 흐려지는 효과도 없어집니다).
- 배경 `rgba(255,255,255,0.1)`(행 전체, 거의 투명), 높이 62.
- 로고: `logo_reborn.png`(1000×250, 안쪽 여백 있음). Figma는 169×42 영역에 이미지를 꽉 채우고 `left −11.32%`, `top −0.64%` 오프셋을 줘서 글자가 영역 왼쪽 끝(x24)에서 시작하게 합니다. 글자가 보이는 폭은 약 130px입니다.
- 알림 버튼: 44×44 원, 배경 `bellButton`, 가운데 24×24 검정 `bell.svg`. Figma 프레임에는 읽지 않음 표시 점이 없으며, 접근성 라벨에는 읽지 않은 알림 수를 알립니다.

### 5.2 기록 카드 — Before (`UnWrite`, 최신 안 `736:301`)
- 354×**268**, 배경 `cardWhite`, **테두리 1px `cardBorder`**(안쪽 위에 겹쳐 그려 좌표가 변하지 않음, `AppCard.outlined`), 모서리 24. 안쪽 좌표는 테두리 1px 안쪽 기준이라 바깥 기준으로는 +1(좌우 21).
- 위에서(바깥 기준): 제목 27(높이 20, `recordCardTitleBefore` Bold 18 검정) → 부제 57(높이 20, `recordCardSubtitle` Medium 16, 색 `recordCardSubtitle` `#7D8492`) → **여우원숭이 일러스트 96**(151×98) → 버튼 194(폭 312·높이 52) → 아래 22. 글자는 **왼쪽 정렬**.
- **일러스트(`mascotLemur`):** Figma `핑크 앞치마를 입은 귀여운 여우원숭이 1`. 정사각 PNG(원본 1254×1254, 앱 번들은 604×604로 줄임)를 가로 151·세로 150.77(153.85%)로 놓고 **위쪽 98px만 보이게** 잘라(`ClipRect` + `OverflowBox` 위쪽 정렬), 가로 가운데. 아래 몸통은 버튼 뒤로 숨어 머리·귀·꼬리만 보입니다. 스크린 리더에는 장식이라 읽지 않습니다.
- 버튼: **`ctaSoft`(`#FFAFC7`)**, 모서리 12, 글자 `buttonLarge`(SemiBold 16, 검정)("감정 기록하기") 가운데. `CtaButton(soft: true)`. 누르면 기록 탭을 거치지 않고 작성 화면(`/record/new`)이 바로 열립니다.
- **2026-11-29 개선(Figma와 다름):**
  - 여우원숭이 자리(96~194, 높이 98)에 사용자 제공 캐릭터 이미지(`AppAssets.homeRecordMascot`) 한 장을 가운데 배치합니다. 기록은 아래 `감정 기록하기` 버튼으로 시작합니다.
  - 부제는 어제까지 연속 기록이 있으면 "**5일 연속 기록 중이에요. 오늘 쓰면 6일째!**"로 바뀝니다(없으면 "1분만 천천히 돌아볼까요?").
- 이전 안: 핑크 `cardPink` 카드(172), 가운데 정렬, `cta` 버튼 + 흰 글자(`button` 14). 수정안(`8632:1470`)은 흰 카드(172)이고 일러스트가 없었습니다.

### 5.3 기록 카드 — After (`UnWrite`, 기록 완료)
- 354×399, 배경 `cardPink`, 모서리 24, 안쪽 여백 20, 블록 사이 간격 22.
- (카드 위쪽 y 기준) 아바타 행 20 (높이 44) / 완료 문구 86 (2줄, 높이 48) / 버튼 156 (높이 48) / "출석 체크 >" 제목 226 / 출석 패널 268 (높이 110) / 카드 끝 399(아래 여백 약 21).
- 아바타 행: 원 44(테두리 2px 흰색)가 x 0 / 31 / 62에 겹쳐 있고, 오른쪽 끝에 `seal_check.svg`(44).
- **2026-11-29 개선(Figma와 다름):** 아바타 자리에 **오늘 가장 최근 일기의 감정 캐릭터(44) + 감정 이름(`groupTitle`) + 강도 단계 이름**(`caption`), 오늘 2개 이상 썼으면 "· 오늘 2개"를 붙입니다(`HomeSummary.todayEmotion/todayIntensity/todayCount`).
- 문구: "오늘도 기록 완료!" 줄바꿈 "**6**일 연속 마음을 기록하고 있어요." (`recordCardTitleAfter`, 숫자만 `brand`).
- 버튼: 폭 314, 높이 **48**(Before는 52), 글자 "오늘 기록 보기". **2026-11-29 디자인 리뷰:** 기록을 이미 마쳤으므로 보조 버튼(`CtaVariant.secondary`, 회색)으로 낮췄고, 카드도 연핑크(`cardPink`) 대신 흰 카드, "6"도 검정으로 바꿨습니다(핑크는 인증 마크만). Figma와 다릅니다.
- 출석 패널(314×110, `attendancePanel`, 모서리 12): 왼쪽 15에서 "**6** 일"(`attendanceNumber` brand + `attendanceUnit`), 패널 안 y 약 31 중심. 2026-10-21 디자인부터 **오른쪽 불꽃 아이콘(`fire.svg`)은 없습니다.** 설명 "최장 기록 20일 · 6/20일"(`body` 14 Medium, `onAttendancePanel`) y 약 65 중심, 왼쪽 15. 진행 알약 6개 왼쪽 15·패널 안 y 약 86(43×13, `brand`, 간격 5). 연속 일수는 기록 작성 날짜로 앱에서 계산합니다([FRONTEND.md](./FRONTEND.md)).
- 알약 6개는 모두 `brand`로 채워져 있고(연속 기록 6일일 때의 모습), 연속 일수가 6 미만일 때 빈 알약 모양은 Figma에 없습니다(추정: 앞에서부터 `min(current, 6)`개만 채우고 나머지는 비움, 확인 필요).

### 5.4 신호 카드 (삭제)

2026-11-28 회의로 인물 기능을 없애면서 "최근 관계 신호" 섹션과 신호 카드를 지웠습니다(에셋 `chevron_signal.svg`는 기록 화면에서 계속 씀).

### 5.5 감정 그래프 카드 ("이번 주 감정 흐름")
- 354×180, 배경 `cardWhite`, 모서리 24(수정안은 테두리 없음, 투명 2px 자리 유지). 좌표는 카드 안쪽 기준.
- 제목 `graphTitle` @(18,12) + `chevron_graph.svg`(17) 간격 2. "✦ 9월" `graphMonth` @(18,48). **이모지는 최신 안(`736:267`)에서 숨겨져 있어 그리지 않습니다**(이전 안: 😁 `graphEmoji`, 가장 높은 막대 위). 데이터의 `peakEmoji`는 남아 있지만 화면에 쓰지 않습니다.
- **2026-11-29 개선(Figma와 다름):** "✦ 11월" 대신 "**✦ 11월 넷째 주**"로 몇째 주인지 보여 줍니다(두 달에 걸친 주는 목요일이 있는 달로 셈, `weekOfMonth`). 설명은 데이터로 만든 **두 줄**입니다(`weeklyCaption`, 순수 함수): 첫 줄 "주 초보다 평균 **3.0점 낮아졌어요**"(기록한 날 앞 절반 대비 뒤 절반의 평균 점수 차, 0.5점 미만이면 "주 초와 비슷한 마음"), 둘째 줄 "수요일이 가장 좋았고, 금요일이 가장 힘들었어요."(하루만 기록했으면 "하루 더 쓰면 흐름을 보여 드려요"). 둘째 줄이 있으면 카드가 22(`graphDetailLineHeight`)만큼 길어집니다(180 → 202, 추정). 제목 "이번 주 감정 흐름 >"을 누르면 기록 탭이 아니라 **분석 탭**으로 갑니다. (막대 위 감정 캐릭터는 넣었다가 사용자 요청으로 뺐습니다.)
- **격자선은 바닥선 하나만** 보입니다: y 124(바깥 기준 126), x 18, 폭 314, 두께 1, `gridLine`(`GraphLayout.baselineY`). 이전 안의 위쪽 선 3개(y 61 / 82 / 103)는 최신 안에서 숨겨져 있습니다.
- **좌표 기준 주의:** 제목·격자선·설명·월 라벨·이모지는 테두리(2px) **안쪽** 기준이고, 막대와 요일 라벨은 테두리 **바깥(카드 모서리)** 기준입니다. 구현은 막대·요일 라벨에서 2px를 빼 맞춥니다(`WeeklyEmotionCard._borderInset`).
- 막대 6개(월~토) 폭 27.437, 왼쪽 x 20 / 67.76 / 115.52 / 163.28 / 211.04 / 258.8, 바닥 y 126, 위쪽 모서리 5. **색(2026-11-29 디자인 리뷰로 바꿈):** 오늘 요일 막대만 `barStrong`(진한 핑크), 나머지는 `barMid` 회색 한 가지입니다. Figma 수정안의 값별 핑크 3단계(`#D94F79`/`#FF80A6`/`#FFB3CA`)는 뜻 없는 색 차이라 쓰지 않습니다(`WeeklyEmotionCard.barColor`). 샘플 높이: 월 9 / 화 21 / 수 48 / 목 36 / 금 75.8 / 토 66. **일요일은 막대가 없습니다**(값 없음). 가장 높은 막대 = 75.806px.
- 요일 라벨(월~일 7개) 14 Medium `weekday`, 중심 y 135, 막대 가운데 아래. 글자 상자(폭 13.21)의 왼쪽 x는 월 27.1 / 화 74.9 / 수 122.6 / 목 170.4 / 금 219.2 / 토 266.9 / 일 314.7.
- 설명 `graphCaption` @(18,159) 중심: "긍정적인 감정이 **조금씩 증가**하고 있어요."(강조 부분 `graphCaptionEmphasis` 밑줄).

### 5.6 액션 카드 ("오늘 해볼까요?")
- 제안 4개를 먼저 보여 주고, 더 있으면 `AI 코멘트 제안 펼치기` 버튼으로 나머지를 펼칩니다. 펼침·접기는 `AppMotion.normal`을 쓰며 동작 줄이기에서는 즉시 표시합니다.
- 354×90, `cardWhite`, 모서리 24(수정안은 테두리 없음, 투명 2px 자리 유지), 가로 배치
- 아이콘 타일 48×48(`iconTile`, 모서리 12, 안쪽 6) 안에 `forum.svg`(36).
- 글자 열 폭 215: 제목 `actionTitle`(높이 32) + 부제 `signalText`(`textSecondary`, 높이 16).
- 오른쪽 `radio_circle.svg`(20). After 색(`#EEE6E9`) 파일은 쓰지 않아 지웠습니다.

### 5.7 섹션 제목 줄
- 제목 `sectionTitle`. "오늘 해볼까요?" 오른쪽에 `chevron_section.svg`(20)(Before만). 누르면 기록 탭 체크리스트 칸으로 갑니다. ("최근 관계 신호"의 "전체 보기"는 섹션과 함께 삭제)

### 5.8 하단 탭 바 (`BottomNavTokens`)
- 354×64, 가운데 정렬, 화면 아래에서 34 위(그 아래에 홈 인디케이터 34). 모서리 100(알약).
- 항목 4개: 폭 68, 간격 17, 아이콘 28 + 라벨(`navLabel`), 항목 영역 323×40(위 12). 선택 알약 92×56(`tab_selection.svg`, 선택된 탭 뒤, 왼쪽 x 5 / 89 / 174 / 258).
- 선택된 탭: 아이콘이 `*_active.svg`(진한 분홍 `#D94F79`, Figma 749:1100)로 바뀌고 라벨 색이 `navActive`(`#D94F79`). 나머지는 검정 아이콘 + `textStrong` 라벨.

| 탭 | 라벨 | 기본 아이콘 | 선택 아이콘 |
|---|---|---|---|
| 1 | 홈 | `tab_home.svg` | `tab_home_active.svg` |
| 2 | 분석 | `tab_analysis.svg` | `tab_analysis_active.svg` |
| 3 | 기록 | `tab_record.svg` | `tab_record_active.svg` |
| 4 | 마이 | `tab_my.svg` | `tab_my_active.svg` |

- **iOS 26 이상 (네이티브 `UITabBar`, Liquid Glass):** 탭 바 전체를 시스템이 그립니다(`ios/Runner/NativeTabBarView.swift`를 `lib/shared/widgets/native_tab_bar.dart`가 `UiKitView`로 얹음). 유리 재질, 선택 알약, 알약 이동 애니메이션, VoiceOver는 시스템이 처리합니다. 앱이 정하는 값은 아래뿐이고 모두 이 문서와 `lib/app/theme/`의 값을 Flutter가 네이티브에 넘깁니다.
  - 아이콘: 위 표의 Figma SVG를 Flutter가 28×28(기기 배율) PNG로 그려 넘깁니다(기본=검정, 선택=분홍 파일을 각각 사용).
  - 라벨: Pretendard Bold 10, 자간 −0.1, 색은 기본 `textStrong` / 선택 `brand`. Pretendard는 `CTFontManagerRegisterFontsForURL`로 UIKit에 등록합니다.
  - 크기: 시스템이 알약을 뷰 안쪽 좌우 21(`nativeSideInset`)에서 그리므로 뷰를 354+42 폭으로 만들어 **알약 폭이 354**가 되게 합니다(iOS 26.5·27.0 시뮬레이터에서 측정). 알약 높이는 시스템이 약 62로 정하고(Figma 64) 뷰 안에서 가운데에 놓입니다.
  - 이 모양은 Apple이 그리므로 Figma의 회색 테두리 `navBorder`, 그림자 `navShadow`, 선택 알약 색 `navSelection`은 **쓰이지 않습니다.** 선택 알약 크기와 라벨 위치도 시스템 값(**확인 필요**).
- **iOS 26 미만:** Android와 같은 Flutter 탭 바(배경 블러 강도만 다름)로, Figma 값(반투명 흰색 `navFill` + 테두리 1px `navBorder` + 그림자 `0 4 25 4 navShadow`)에 약한 블러(`iosBlurSigma` 8, **추정**)를 더한 Flutter 탭 바. 그림자는 알약 **바깥쪽에만** 그립니다(반투명 배경 아래로 비쳐 탁해지는 것을 막으려고 알약 모양을 even-odd 경로로 오려낸 영역에 그림). 선택 알약은 탭을 바꿀 때 200ms `easeOut`으로 옆 탭으로 미끄러집니다(**추정**). 알약 위치는 Figma 값(5/89/174/258)과 같고, 화면 폭이 좁아 탭 바 폭이 줄어도(폭 = min(354, 화면 폭 − 48)) 4등분 비율로 따라갑니다.
- **Android (블러 배경):** **Figma 시안이 없습니다(추정).** iOS 26 미만과 같은 Flutter 탭 바에 `BackdropFilter` 가우시안 블러(`androidBlurSigma` 20)를 더한 배경을 씁니다. 블러 강도·불투명도는 확인 필요.
- 탭 바 위치: 화면 아래에서 `max(시스템 하단 여백, 34)`만큼 위. 탭 바에 가려지지 않게 스크롤 화면의 아래 여백은 `scrollBottomPadding`(148)을 씁니다.
- 플랫폼 분기는 한 곳(`AppBottomNavBar`)에서만 합니다: iOS 26 이상 → 네이티브, 그 외 → Flutter 탭 바.
- 네이티브 탭 바는 탭을 누르면 Dart로 index를 알리고(`onTap`), Dart에서 탭이 바뀌면(화면 안 버튼 등) 선택 표시를 맞춥니다(`setSelectedIndex`). 같은 탭을 다시 누르면 그 탭의 첫 화면으로 돌아갑니다.
- **스크롤 가장자리 효과(Figma `Scroll Edge Effect - Soft`)는 쓰지 않습니다.** 탭 바 뒤에서 내용이 흐려지는 구간(블러·배경색 베일)을 요청으로 제거했습니다(2026-10-23). 내용은 탭 바 뒤로 그대로 지나갑니다.

### 5.9 공통 컴포넌트

토글·모달·토스트·설정 목록 등 공통 컴포넌트는 [DESIGN_SYSTEM.md](./DESIGN_SYSTEM.md) 7장(컴포넌트 카탈로그)으로 옮겼습니다.

## 6. 에셋 목록

`lib/app/theme/app_assets.dart`의 상수와 파일, Figma 노드의 대응입니다. 아이콘은 Figma가 내려준 SVG를 그대로 쓰며 `flutter_svg`로 그립니다(색을 코드에서 바꾸지 않음: 선택 상태는 파일이 다릅니다).

| 상수 | 파일 | 크기 | 쓰이는 곳 |
|---|---|---|---|
| `tabHome` / `tabHomeActive` | `assets/icons/ui/tab_home(_active).svg` | 28 | 탭 1 (`house-fill`) |
| `tabAnalysis` / `tabAnalysisActive` | `tab_analysis(_active).svg` | 28 | 탭 2 분석 (Iconsax Bold `chart-square`, Figma `913:482`의 `913:596`. 28 상자 안 2.333 안쪽에 23.3 아이콘. Figma의 28×28 마스크는 모양에 영향이 없어 뺐음) |
| `tabRecord` / `tabRecordActive` | `tab_record(_active).svg` | 28 | 탭 3 (기록) |
| `tabMy` / `tabMyActive` | `tab_my(_active).svg` | 28 | 탭 4 마이 (Figma `account_circle`, 749:1100). Figma 내보내기에 들어 있던 28×28 전체를 덮는 마스크는 `flutter_svg`가 못 그릴 수 있고 모양에 영향이 없어 빼고, 경로는 그대로 뒀습니다 |
| `tabSelection` | `tab_selection.svg` | 92×56 | 선택 알약 |
| `forum` | `forum.svg` | 36 | 액션 카드 |
| `bell` | `bell.svg` | 24 | 알림 버튼 |
| `sealCheck` | `seal_check.svg` | 44 | After 기록 카드 |
| `chevronSignal` | `chevron_signal.svg` | 20 | 신호 카드 |
| `chevronGraph` | `chevron_graph.svg` | 17 | 그래프 제목 |
| `chevronSeeAll` | `chevron_see_all.svg` | 11.3×14 | "전체 보기" |
| `chevronSection` | `chevron_section.svg` | 20 | "오늘 해볼까요?"(Before) |
| `chevronAttendance` | `chevron_attendance.svg` | 20 | "출석 체크 >" |
| `radioCircle` | `radio_circle.svg` | 20 | 액션 카드 오른쪽 원 |
| `logo` | `assets/images/logo_reborn.webp` | 1000×250 | 헤더 로고 |
| `mascotLemur` | `assets/images/mascot_lemur.webp` | 604×604 (원본 1254×1254, 표시 151×150.77에서 위 98만 보임) | 기록 카드(Before) 일러스트 (Figma `736:309`, 배경 투명) |

- **아이콘 출처:** 하단 탭 바의 투데이·관계·기록은 Phosphor Icons(`house-fill`, `users-fill`, 기록), 전체는 Iconsax(`menu`)입니다. 알림 종(`bell`, `bell_unread`)은 Phosphor(Figma 컴포넌트 `828:959`)이고, 그 밖의 홈 아이콘(`forum`, 화살표류, `seal-check-fill`)의 출처는 확인하지 못했습니다(확인 필요). 새 아이콘이 필요하면 두 라이브러리에서 SVG로 받아 `assets/icons/ui/`에 넣습니다(Flutter 패키지는 쓰지 않음).
- 폰트: `assets/fonts/Pretendard-{Regular,Medium,SemiBold,Bold,ExtraBold}.otf` (v1.3.9, SIL OFL 1.1, `OFL-LICENSE.txt`). pubspec에서 weight 400/500/600/700/800으로 등록.
- Figma 에셋 URL은 7일 후 만료되므로 이미 이 레포에 내려받아 두었습니다. 새 에셋이 필요하면 디자이너에게 SVG/PNG를 받아 `assets/icons/ui/`에 넣고 `AppAssets`에 상수를 추가합니다.
- `tab_selection.svg`는 Figma가 내려준 파일에서 배경 블러용 `foreignObject`·`mix-blend-mode`를 지우고 알약 도형(`#EDEDED`)만 남겼습니다. `flutter_svg`가 `foreignObject`를 처리하지 못해 "unhandled element" 경고를 냈기 때문이고, 그려지는 모양은 같습니다.
- 번들에서 앱 아이콘 원본(`assets/icons/reborn_app_icon_1024.png`)은 제외하려고 `assets/icons/ui/` 폴더만 선언했습니다.

## 7. 확인이 필요한 부분 (추정으로 처리한 것)

1. (제거됨) 상단 배경 그라디언트는 수정안에서 없어짐
2. (결정됨) 헤더는 고정 + 블러 배경으로 구현(사용자 요청)
3. After의 기록 카드 아래 간격 23 vs Before 35 (→ 35로 통일)
4. Before에만 있는 "오늘 해볼까요? >" 화살표와 액션 카드 원 색 차이
5. Android 하단 탭 바 (Figma 시안 없음, 블러 값 추정), iOS 26 미만 탭 바 블러 강도(8)와 알약 이동 애니메이션, iOS 네이티브 탭 바가 Figma와 달라지는 부분(알약 높이 62 vs 64, 선택 알약 모양·색, 테두리·그림자)
6. 연속 일수가 6 미만일 때 출석 알약의 빈 모양, 샘플 아바타 사진 처리
7. (제거됨) 스크롤 가장자리 효과는 쓰지 않음
8. 이모지·가변 폰트 설정은 플랫폼에 따라 Figma와 다를 수 있음
9. (제거됨) 스크롤 가장자리 효과는 쓰지 않음(사용자 요청, 2026-10-23)
10. (제거됨) 상단 그라디언트 색
11. Figma 섹션 메모 "그날 적어놓았던 기록을 보여줌 →": 섹션 밖의 화면으로 가는 동작으로 보이며 디자인을 아직 못 봄
12. 그래프 막대 색 3단계를 정하는 값 구간(0.5 / 0.9)은 Figma에 규칙이 없어 샘플 막대에서 정한 추정
13. Home After(`466:2704`)는 수정안이 없어 핑크 카드 그대로(Before는 흰 카드로 바뀜) — 맞춰야 하는지 확인
14. 공통 컴포넌트 중 토글·세그먼트·토스트·바텀시트·CTA·알림 종·스켈레톤은 Figma 컴포넌트 섹션(`749:337`) 값으로 바꿨다([DESIGN_SYSTEM.md](./DESIGN_SYSTEM.md) 7장). 모달·설정 목록의 치수와 모달 확인 버튼 `brand`, 위험 색 `danger`/`dangerTile`, 가림막 `scrim`은 아직 추정(토스 구조 참고)
15. 상단 바 블러: 날짜 글자가 번져 헤더 아래 옅은 회색 자국이 보임(블러 유지 여부 결정 필요)
16. 팔레트 프레임의 `FFF5F8`·`A46273`·노랑 2색의 용도

## 8. 지켜야 할 규칙

- 화면 코드에 색(`Color(0x…)`), 글자 크기·굵기·자간, 모서리, 에셋 경로를 직접 쓰지 않습니다. 없는 값이 필요하면 `lib/app/theme/`에 상수를 추가하고 이 문서에도 적습니다.
- 값을 바꾸면 이 문서, `lib/app/theme/`, `test/app/theme/app_theme_test.dart`를 같이 고칩니다.
- 구현한 화면은 iOS 시뮬레이터와 Android 에뮬레이터에서 실행해 `docs/design/`의 스크린샷과 나란히 비교합니다.
- (DESIGN_SYSTEM.md 9장으로 이동) **머티리얼(구글) 위젯을 화면에서 직접 쓰지 않습니다**: `Switch`, `SnackBar`, `AlertDialog`/`Dialog`+`TextButton`, `InkWell` 번짐 효과 대신 `lib/shared/widgets/`의 `AppToggle`, `showAppToast`, `showAppConfirmDialog`/`showAppDialog`, `SettingsGroup`/`SettingsRow`, `AppTextButton`, `Pressable`을 씁니다(5.9).

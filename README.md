# 🎀 RE:BORN — 관계를 돌아보고, 다시 시작하다

> **Re:Born은 단순한 감정 기록 앱을 넘어, 감정을 돌아보고 인간관계를 관리·개선하도록 돕는 앱입니다.**

- **프로젝트 기간**: 2026.08.23 ~ 2026.12.16 (미림마이스터고 1학년 소프트웨어 챌린지)
- **팀명**: Team Spaklx

![서비스 소개](docs/images/01-intro.png)

---

## 기획 배경 및 문제 정의

- **디지털 소통**: 비대면·메신저 중심 소통이 늘어나며 관계 속 감정의 맥락을 놓치기 쉽습니다.
- **감정적 갈등**: 관계에서 겪는 감정을 제때 정리하지 못하면 갈등이 반복되거나 회피로 이어집니다.
- **도구의 부족**: 단순 일기장이나 메모 앱만으로는 감정 변화와 관계의 흐름을 한눈에 돌아보기 어렵습니다.

---

## 핵심 기능

### 1. 로그인 & 둘러보기
- Supabase Auth 기반 이메일 로그인·회원가입 지원
- 로그인 없이도 실제 화면과 흐름을 체험할 수 있는 **둘러보기(`DEMO_SEED`)** 모드 제공

![로그인 및 둘러보기](docs/images/02-login.png)

### 2. 감정·일기·메모 기록 & AI 코멘트
- **감정 기록**: 7가지 감정 캐릭터, 감정 강도(1~5단계), 영향 요인(친구·SNS·일·운동·연인 등)과 일기 작성
- **AI 코멘트 & 행동 추천**: 기록 내용을 바탕으로 **OpenAI API (`gpt-6.1-terra`)**가 맞춤 코멘트(말투 설정 가능)와 작은 실천 행동을 제안하며, 바로 체크리스트에 담을 수 있습니다.

![감정 기록 및 AI 코멘트](docs/images/03-record-ai.png)

### 3. 체크리스트 & 기록 달력 · 목록
- **체크리스트**: AI가 추천한 행동이나 직접 추가한 할 일의 달성률 관리
- **기록 달력 & 목록**: 월별 감정 캘린더, 감정 비율 바, 감정별 필터링 목록으로 지난 기록 회고

![체크리스트 및 기록 달력](docs/images/04-calendar-todo.png)

### 4. 감정 흐름 분석 & 마이페이지
- **감정 흐름 분석**: 주간·월간·6개월·1년 단위 감정 점수 추세 그래프와 하이라이트 인사이트 제공
- **마이페이지**: 총 기록·연속 기록 통계, 알림 설정, 화면 모드(라이트/다크), 기기 암호·생체인증 앱 잠금, AI 코멘트 말투 설정

![감정 흐름 분석](docs/images/05-analysis.png)

![기록 목록 및 마이페이지](docs/images/06-mypage.png)

---

## TECH STACK

### Languages & Framework
<p>
  <img src="https://skillicons.dev/icons?i=dart,flutter,ts" />
</p>

- **Frontend**: Flutter, Dart (`flutter_riverpod`, `go_router`, `flutter_svg`, `lottie`, `local_auth`, `flutter_local_notifications`)
- **Backend / Edge Functions**: Supabase (Auth, PostgreSQL + RLS, Edge Functions · Deno/TypeScript)
- **AI Model**: OpenAI Responses API (`gpt-6.1-terra`)

### Tools & Collaboration
<p>
  <img src="https://skillicons.dev/icons?i=supabase,github,discord,vscode,figma,notion" />
</p>

---

## 프로젝트 구조

```text
lib/
├── app/         # 라우터(go_router), 테마, 전역 Provider
├── core/        # 공통 유틸, 네트워크·보안 설정
├── features/    # auth, onboarding, home, record, entries, analysis, todos, ai_comment, notifications, settings
└── shared/      # 공용 위젯·컴포넌트
supabase/
├── functions/   # ai-comment (OpenAI gpt-6.1-terra), delete-account
└── migrations/  # PostgreSQL 스키마 및 RLS 마이그레이션
```

---

## 실행 방법

### 사전 요구사항
- **Flutter SDK `3.47.0` 이상** (내장 **Dart `3.13.0` 이상, `4.0.0` 미만**): 커밋된 `pubspec.lock` 기준입니다. 설치된 버전은 `flutter --version`으로 확인하세요.
- iOS 시뮬레이터(Xcode) 또는 Android 에뮬레이터(Android Studio)

### 앱 실행
```bash
git clone https://github.com/TeamSpaklx/Re_Born.git
cd Re_Born
flutter pub get
flutter run
```

- `lib/core/config/supabase_config.dart`에 Supabase 연결 설정이 포함돼 있어 별도 `.env` 없이 바로 실행됩니다.
- 계정 가입 없이도 로그인 화면의 **둘러보기**로 주요 기능을 체험할 수 있습니다.

### 테스트
```bash
flutter test
```

---

## TEAM SPAKLX

| <img src="https://github.com/Linkshimcat.png" width="160" alt="Linkshimcat 프로필"> | <img src="https://github.com/heekungkkk.png" width="160" alt="heekungkkk 프로필"> | <img src="https://github.com/gy-urii.png" width="160" alt="gy-urii 프로필"> |
| :---: | :---: | :---: |
| **[이윤재](https://github.com/Linkshimcat)** | **[고희경](https://github.com/heekungkkk)** | **[김규리](https://github.com/gy-urii)** |
| Frontend · UI/UX | Backend | Backend |

- **백하은**: UI/UX Design

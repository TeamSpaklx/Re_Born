# 기술 스택

리본(Re:Born)에서 **실제로 쓰는 기술**을 정리한 문서입니다. [SPEC.md](./SPEC.md)와 다른 내용이 있으면 이 문서를 따릅니다.
새 라이브러리를 추가하거나 바꿀 때는 PR에서 이 문서도 함께 고쳐 주세요.

## 확정

| 영역 | 사용 기술 | 비고 |
|---|---|---|
| 앱 | Flutter (stable 3.47.4), Dart `^3.12.0` | 팀 기준 버전 |
| 대상 OS | **iOS와 Android 둘 다 (확정, SPEC 11장 3번)** | 코드는 둘 다 잘 동작해야 하고 플랫폼 설정(Info.plist, AndroidManifest)은 항상 양쪽 다 처리합니다. **확인은 팀원 기기에 따라 나눕니다: Windows 기기는 Android만, Mac 기기는 Android와 iOS 둘 다.** iOS 전용 코드는 `ios/`와 `Platform` 분기 안에만 두어 Windows에서도 Android 빌드가 깨지지 않게 합니다 |
| 폰트 | Pretendard (400·500·600·700·800) | `assets/fonts/`, 라이선스 SIL OFL 1.1 (`OFL-LICENSE.txt`) |
| 아이콘 | `flutter_svg` ^2.3.0 + Figma에서 내려받은 SVG | `assets/icons/ui/`, 경로는 `lib/app/theme/app_assets.dart`. 원본 라이브러리: 하단 탭 아이콘은 Figma 그대로(홈·기록 Phosphor fill, 분석 Iconsax Bold `chart-square`, 마이 Figma), 그 밖의 UI 아이콘은 Phosphor Bold SVG(MIT, `ph_*_bold.svg`), 화살표(꺾쇠)만 Iconsax Linear `arrow-right-1`(`ix_arrow_right.svg`) (아이콘 패키지는 쓰지 않음) |
| 디자인 기준 | Figma 홈 화면 (100% 일치 목표) | [DESIGN_SYSTEM.md](./DESIGN_SYSTEM.md), 값은 `lib/app/theme/` 상수만 사용 |
| 인증 | 메모리 구현 | 이메일·비밀번호 가입·로그인은 시연용 메모리 구현이며 앱 재시작 시 계정 초기화(로그인 상태만 유지) |
| 프로필 사진 | `image_picker` ^1.2.4 | 갤러리·카메라에서 사진 한 장(긴 변 1024로 축소). iOS `Info.plist`에 사진·카메라 사용 문구. 사진은 지금 메모리에만 저장 |
| 알림 권한·리마인드 | `flutter_local_notifications` ^22.3.2, `timezone` ^0.11.2, `flutter_timezone` ^5.1.1 | iOS·Android 13+ OS 알림 권한 요청과 매일 정시 로컬 알림(기록 리마인드). 기기 시간대는 `flutter_timezone`, 예약은 `timezone`. 서버·FCM 푸시는 아님. Android는 desugaring·`POST_NOTIFICATIONS`·부팅 receiver 설정(`android/app`), iOS는 `AppDelegate`에서 알림 델리게이트 설정. 알림음은 커스텀 WAV 1개(`android/app/src/main/res/raw/reborn_notification.wav`, `ios/Runner/reborn_notification.wav`)이며 안드로이드 채널은 `daily_reminder_v2`. Android 상태바 알림 아이콘은 흰색 단색 로고(`drawable-*/ic_notification.png`)이고, 아이콘·소리가 릴리스 리소스 축소로 지워지지 않게 `res/raw/keep.xml`로 지킨다 |
| 앱 잠금 | `local_auth` ^3.0.2, `shared_preferences` ^2.5.6 | 둘 다 flutter.dev 공식 패키지. 로그인 없이도 기록을 지키려고 기기 인증(Face ID·Touch ID·지문·기기 암호)으로 앱 진입을 막는다(`lib/core/platform/device_auth_service.dart`, `lib/features/security/`). `shared_preferences`는 잠금 켜짐 여부 하나만 저장한다(다른 설정은 아직 메모리라 재시작하면 사라지지만 잠금은 그러면 의미가 없음). iOS `Info.plist`에 `NSFaceIDUsageDescription`, Android는 `MainActivity`가 `FlutterFragmentActivity`이고 `LaunchTheme`이 `Theme.AppCompat` 계열(`androidx.appcompat` 의존성 추가, local_auth 요구 사항). Android 13+는 `reborn/app_lock` 채널로 최근 앱 미리보기를 끈다 |
| 완료 애니메이션 | `lottie` ^3.8.2 | 기록 저장 직후 체크 애니메이션(`SuccessBurst`, `assets/lottie/record_success.json`)을 재생한다. 벡터라 작고 선명하며, 재생·정지를 코드로 다뤄 '동작 줄이기'면 마지막 장면만 보여 준다. GIF·MP4보다 가볍고 색을 유지한다 |
| 상태 관리 | `flutter_riverpod` ^3.4.3 | 앱 최상단 `ProviderScope`, 데이터는 Repository를 Provider로 주입 ([FRONTEND.md](./FRONTEND.md)) |
| 라우팅 | `go_router` ^18.1.1 | `lib/app/router.dart`, 하단 탭은 `StatefulShellRoute.indexedStack`(탭마다 상태 유지) |
| 화면 데이터 | Supabase `entries`·`ai_feedback`·`todos` | `SupabaseEntriesRepository`·`SupabaseTodosRepository`로 저장. 둘러보기는 빈 메모리 저장소, Supabase 없는 테스트는 기존 샘플 사용 |
| 클라이언트 SDK | `supabase_flutter` 2.17.2 | 초기화: `lib/main.dart`, 설정: `lib/core/config/supabase_config.dart` |
| 감정 점수·키워드 | Flutter 앱 내부 규칙 기반 계산 | 강도 1~5단계 × 감정 방향 |
| AI 코멘트 | Supabase `ai-comment` → OpenAI Responses API (SPEC 6.7) | 앱은 `SupabaseAiCommentService`로 함수만 호출. 둘러보기·Supabase 없는 테스트는 `FakeAiCommentService`. 배포 절차는 [AI_COMMENT_REVIEW.md](./AI_COMMENT_REVIEW.md) |
| 린트 | `flutter_lints` 6 | `analysis_options.yaml` |
| 검증 | 로컬 `flutter analyze` + `flutter test` | 자동 Flutter CI가 없어 PR에 실행 결과를 기록 |

## 쓰지 않는 것

- **Firebase / Firestore**: SPEC의 `users/{uid}/entries/{entryId}` 같은 경로는 Firestore 시절 표기입니다. PostgreSQL 테이블 + `user_id` 컬럼 + RLS로 읽어 주세요.
- **앱에서 외부 AI API 직접 호출**: AI 코멘트는 백엔드를 거칩니다. AI API 키는 앱에 넣지 않습니다 (SPEC 6.7).
- **별도 서버**: Supabase SDK로 기록·체크리스트·설정을 저장합니다.
- **SwiftUI, WidgetKit, ActivityKit**: SPEC 6장 스택에 적혀 있지만 MVP 범위가 아닙니다.

## 서버 (Supabase)

`supabase/`에 마이그레이션과 Edge Function을 둡니다(`main`). 함수는 Deno에서 돌고, 앱의 `pubspec.yaml`과 별개로 아래 패키지를 씁니다.

| 패키지 | 쓰는 곳 | 이유 |
|---|---|---|
| `npm:@supabase/server@1` | `functions/delete-account`, `functions/ai-comment`(1.10.0 고정) | 호출한 사용자를 확인하는 Supabase 권장 방식. AI 함수는 관리자 client를 사용하지 않음 |
| `npm:@supabase/supabase-js@2` | `functions/delete-account` | 계정을 지우기 전에 비밀번호를 다시 확인하는 별도 client |

## 폴더 구조

```
lib/
  main.dart          앱 진입점, 시스템 바 설정, 첫 프레임 뒤 Supabase 초기화
  app/               앱 전체 설정 (app.dart 앱 위젯, router.dart 라우팅, main_shell.dart 하단 탭 틀)
    theme/           색·글자·모서리·간격·탭 바 치수·에셋 경로 상수, ThemeData
  core/              공통 기반 (config, 상수, 유틸)
  features/<기능>/   기능별 {models, data, presentation} (예: home, relations, record, all)
  shared/            여러 기능이 같이 쓰는 위젯·모델
assets/
  fonts/             Pretendard
  icons/ui/          Figma에서 내려받은 SVG 아이콘
  images/            로고 등
docs/                명세서, 디자인 시스템, 프론트 문서 (design/ 은 Figma 스크린샷)
```

## 화면 규칙

- **하단 탭 4개:** 투데이(홈) / 관계 / 기록 / 전체. Figma가 있는 화면은 홈뿐이고(2026-11-17 리디자인, 배경 `#F2F2F4`), 관계·기록·전체 탭과 로그인·가입·알림 등은 레퍼런스를 해석해 만들었습니다(FRONTEND.md 2장). 토글·모달·토스트·설정 목록은 Figma에 없어 Reborn 공통 컴포넌트로 만들어 쓰고 머티리얼 위젯은 쓰지 않습니다(DESIGN_SYSTEM.md 7장).
- **고정 규칙:** 글자 크기 배율 1.0(시스템 글자 크기 설정 무시), 세로 방향만. 라이트/다크는 설정의 화면 모드(기본 기기 설정 따르기 / 라이트 / 다크)로 고르며(`AppColors.light`/`AppColors.dark`) 색은 `AppColors` 팔레트로만 씁니다. Android 네이티브 런치 배경도 라이트/다크 리소스를 사용합니다. Android 12 이상에서는 화면 모드 선택을 `reborn/theme_mode` 채널로 OS에 저장해 다음 시스템 스플래시부터 앱 모드에 맞춥니다(기존 설치는 업데이트 첫 실행 때 동기화). Android 11 이하는 초기 시스템 시작 화면이 기기 모드를 따르고, 앱 프로세스가 준비되면 AppCompat에 앱 모드를 적용합니다. iOS 네이티브 런치는 아직 흰색 고정입니다.
- 앱은 스플래시(`/splash`, Figma `805:953`)에서 시작해 투데이(`/today`)로 넘어갑니다. 로그인 화면은 지웠고 새 디자인이 나오면 추가합니다. 시작 경로는 `initialLocationProvider`이며, Supabase 초기화는 첫 프레임 뒤에 시작합니다(화면이 Supabase를 쓰기 시작하면 그 전에 끝나도록 바꿀 것).
- iOS와 Android는 첫 Flutter 프레임을 준비하는 동안 보이는 네이티브 시작 화면(`LaunchScreen.storyboard`, `launch_background.xml`)에도 시작 배경(Android는 모드별 색, iOS는 흰색) + 가운데 로고(160) + 아래 "TeamSpaklx"(Pretendard 글자를 이미지로 만들어 `LaunchBrand`·`launch_brand.png`로 넣음)를 두어 Flutter 스플래시와 이어서 보이게 합니다. Android 12+ 시스템 스플래시는 `values-v31/styles.xml`에서 로고와 배경을 지정하고, 배경은 Flutter의 `splashBackground`와 같은 색을 씁니다. Android 구버전의 팀 표기 이미지는 배경 모드에 맞는 글자색으로 틴트합니다.
- 하단 탭 바는 플랫폼별로 다릅니다: **iOS 26 이상 = 네이티브 `UITabBar`(Liquid Glass)**, iOS 26 미만·Android = Flutter가 그린 탭 바(블러). 분기는 `lib/shared/widgets/app_bottom_nav_bar.dart` 한 곳이고, 네이티브 쪽은 `ios/Runner/NativeTabBarView.swift`(플랫폼 뷰)와 `lib/shared/widgets/native_tab_bar.dart`입니다. 새 패키지는 쓰지 않습니다.
- iOS 네이티브 탭 바(Liquid Glass)는 **Xcode 26 이상(iOS 26 SDK)으로 빌드**해야 유리 모양이 나옵니다. iOS 시뮬레이터 런타임 26.5와 27.0에서 확인했습니다.
- 세로 고정은 iOS `Info.plist`와 Android `AndroidManifest.xml`에서 합니다.

## 보안 규칙

- 앱에는 Supabase **publishable key**만 둡니다. `service_role` 키나 비밀 키는 절대 커밋하지 않습니다.
- 현재 브랜치는 사용자 데이터 테이블에 연결하지 않습니다.

## 미정 (팀 결정 필요)

정해지면 위 "확정" 표로 옮겨 주세요.

| 항목 | 후보 | 비고 |
|---|---|---|
| 그래프 (F-09) | fl_chart 등 | 홈의 주간 막대 그래프는 Figma 그대로 직접 그리므로 라이브러리가 필요 없음 |
| 푸시 알림 (F-10) | FCM / 로컬 알림 / 미도입 | MVP 이후 확장 기능 |
| 오류 수집 (F-12) | 앱 내부 처리만 / 외부 도구 | MVP는 앱 내부 처리만 |

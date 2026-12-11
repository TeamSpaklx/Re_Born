# 마이 탭 설정 행 아이콘 Phosphor Bold 교체 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 마이 탭 설정 행 왼쪽 아이콘 8개(사용자가 표시한 부분)를 Iconsax Linear에서 Phosphor Bold로 바꾼다.

**Architecture:** Phosphor 공개 저장소의 Bold SVG를 `assets/icons/ui/ph_*_bold.svg`로 넣고 `AppAssets`에 상수를 더한 뒤, `settings_section.dart`의 행들만 새 상수로 바꾼다. 같은 `ix_*` 파일을 쓰는 다른 화면(알림 화면 설정 버튼, 기록·체크리스트 밀어서 삭제, 프로필 사진 삭제)은 그대로 둔다.

**Tech Stack:** Flutter, `flutter_svg`(기존 `TintedSvg`로 색 입힘), 아이콘 패키지 없음.

**Spec:** 사용자 요청(2026-12-05, 마이 탭 스크린샷에 표시) — "표시한 부분을 phosphoricons Bold로". 시안은 시뮬레이터 캡처로 확인받는다.

**Branch:** `frontend-integration`에서 새 브랜치 `feat/my-tab-phosphor-icons` (분석 탭 PR #63 브랜치와 섞지 않는다). 이 계획 문서도 그 브랜치에 커밋한다.

## Global Constraints

- 아이콘 Flutter 패키지(phosphor_flutter 등)를 추가하지 않는다. SVG 파일만 넣는다(TECH_STACK.md).
- SVG 출처: `https://raw.githubusercontent.com/phosphor-icons/core/main/raw/bold/<이름>-bold.svg` (MIT).
- 경로는 `AppAssets` 상수로만 쓴다. 화면 코드에 경로 문자열 금지(AGENTS.md UI 규칙).
- 색은 지금처럼 `TintedSvg`의 `context.colors`(일반 `iconStrong`, 위험 행 `danger`).
- 크기는 지금 행 아이콘 크기(`ComponentLayout.settingsIconSize`, 24) 그대로.
- iOS·Android 둘 다 같은 에셋을 쓴다(플랫폼 분기 없음).
- 커밋 메시지 한국어 + `feat:`/`docs:` 접두사, AI 도구 표기 없음. PR은 요청 시 `frontend-integration` 대상.

## 아이콘 매핑

| 행 | 지금 (Iconsax Linear) | 바꿀 것 (Phosphor Bold) | 새 파일 / 상수 |
|---|---|---|---|
| 알림 | `ix_notification` | `bell-bold` | `ph_bell_bold.svg` / `phBellBold` |
| 알림 설정 | `ix_setting` | `gear-six-bold` | `ph_gear_six_bold.svg` / `phGearSixBold` |
| 화면 모드 | `ix_moon` | `moon-bold` | `ph_moon_bold.svg` / `phMoonBold` |
| 앱 잠금 (기기 암호) | `ix_lock` | `lock-bold` | `ph_lock_bold.svg` / `phLockBold` |
| 코멘트 말투 | `ix_message_text` | `chat-centered-text-bold` | `ph_chat_centered_text_bold.svg` / `phChatCenteredTextBold` |
| 로그아웃 | `ix_logout` | `sign-out-bold` | `ph_sign_out_bold.svg` / `phSignOutBold` |
| 기록 전체 삭제 | `ix_trash` (`AppAssets.trash`) | `trash-bold` | `ph_trash_bold.svg` / `phTrashBold` |
| 계정 삭제 | `ix_profile_delete` | `user-minus-bold` | `ph_user_minus_bold.svg` / `phUserMinusBold` |

시안에서 다른 모양을 고르면(예: 톱니 `gear`, 자물쇠 `lock-simple`, 말풍선 `chat-text`) 이 표의 Phosphor 이름만 바꾼다.

## Review Focus

- 다크 모드에서 Bold 아이콘이 `iconStrong` 색으로 보이는지 — Phosphor SVG는 `currentColor` 선(stroke)이라 `ColorFilter srcIn`으로 칠해져야 한다.
- 위험 행(기록 전체 삭제·계정 삭제)의 아이콘이 글자와 같은 `danger` 빨강인지.
- 다른 화면의 `AppAssets.trash`·`ixSetting` 쓰임(밀어서 삭제, 알림 화면 설정 버튼, 프로필 사진 삭제)이 바뀌지 않았는지.
- 설정 행 오른쪽 꺾쇠는 여전히 Iconsax Linear `ix_arrow_right`라 굵기가 섞인다 — 이번 범위 밖, 시안 확인 때 사용자에게 물어본다.
- Android에서 SVG의 `<rect fill="none">` 배경이 칠해지지 않는지(iOS 시안에서는 문제없음).

---

### Task 1: Phosphor Bold 에셋과 상수

**Files:**
- Create: `assets/icons/ui/ph_bell_bold.svg`, `ph_gear_six_bold.svg`, `ph_moon_bold.svg`, `ph_lock_bold.svg`, `ph_chat_centered_text_bold.svg`, `ph_sign_out_bold.svg`, `ph_trash_bold.svg`, `ph_user_minus_bold.svg`
- Modify: `lib/app/theme/app_assets.dart` (상수 8개 + `all` 목록)
- Test: `test/app/theme/app_theme_test.dart` (기존 에셋 존재 검사가 `AppAssets.all`을 돈다)

**Interfaces:**
- Produces: `AppAssets.phBellBold`, `phGearSixBold`, `phMoonBold`, `phLockBold`, `phChatCenteredTextBold`, `phSignOutBold`, `phTrashBold`, `phUserMinusBold` (모두 `static const String`, `'$_icons/ph_<이름>_bold.svg'`)

- [ ] **Step 1:** 상수 8개를 선언하고 `AppAssets.all`에 넣는다(파일은 아직 없음). `flutter test test/app/theme/app_theme_test.dart` → Expected: 에셋 존재 검사 FAIL (파일 없음).
- [ ] **Step 2:** 매핑 표의 URL에서 SVG 8개를 받아 위 파일 이름으로 저장. 각 파일이 `<svg ... viewBox="0 0 256 256">`로 시작하는지 확인.
- [ ] **Step 3:** `flutter test test/app/theme/app_theme_test.dart` → Expected: PASS.
- [ ] **Step 4:** 상수 위 주석: "마이 탭 설정 행 아이콘. Phosphor Icons Bold(MIT), raw/bold/<이름>-bold.svg."
- [ ] **Step 5:** Commit `feat: 마이 탭 설정 아이콘용 Phosphor Bold 에셋 추가`

### Task 2: 마이 탭 설정 행에 적용

**Files:**
- Modify: `lib/features/all/presentation/widgets/settings_section.dart:124,132,138,152,165,171,177,235`
- Test: `test/features/all/all_flow_test.dart` (기존 `pumpAll` 헬퍼 사용)

**Interfaces:**
- Consumes: Task 1의 `AppAssets.ph*Bold` 상수 8개.

- [ ] **Step 1: 실패하는 테스트** — `all_flow_test.dart`에 추가:

```dart
testWidgets('마이 탭 설정 행 아이콘은 Phosphor Bold다', (tester) async {
  await pumpAll(tester);
  bool uses(String asset) => find
      .byWidgetPredicate((w) => w is TintedSvg && w.asset == asset)
      .evaluate()
      .isNotEmpty;
  for (final asset in [
    AppAssets.phBellBold,
    AppAssets.phGearSixBold,
    AppAssets.phMoonBold,
    AppAssets.phLockBold,
    AppAssets.phChatCenteredTextBold,
    AppAssets.phSignOutBold,
    AppAssets.phTrashBold,
    AppAssets.phUserMinusBold,
  ]) {
    expect(uses(asset), isTrue, reason: asset);
  }
  for (final old in [
    AppAssets.ixNotification,
    AppAssets.ixMoon,
    AppAssets.ixLock,
    AppAssets.ixMessageText,
    AppAssets.ixLogout,
    AppAssets.ixProfileDelete,
  ]) {
    expect(uses(old), isFalse, reason: old);
  }
});
```

(`pumpAll` 화면 높이 1400에서 계정 섹션이 안 그려지면 먼저 위로 끌어 내린 뒤 검사한다.)

- [ ] **Step 2:** `flutter test test/features/all/all_flow_test.dart` → Expected: 새 테스트만 FAIL (`phBellBold`를 쓰는 위젯 없음).
- [ ] **Step 3:** `settings_section.dart`의 8개 `iconAsset`을 매핑 표대로 바꾼다. 다른 파일은 건드리지 않는다.
- [ ] **Step 4:** `flutter test` 전체 → Expected: 모두 PASS. `flutter analyze` → 새 error/warning 0.
- [ ] **Step 5:** `docs/DESIGN_SYSTEM.md` 219행 아이콘 문단에 "마이 탭 설정 행 아이콘 8개는 Phosphor Bold(`ph_*_bold.svg`)"를 추가하고, Iconsax 목록에서 lock·notification·moon·message-text·logout·profile-delete는 빼거나 "다른 화면용"으로 정리. `docs/TECH_STACK.md` 13행 출처에 Phosphor Bold 추가.
- [ ] **Step 6:** Commit `feat: 마이 탭 설정 행 아이콘을 Phosphor Bold로 교체`, push, 시뮬레이터에서 마이 탭 라이트/다크 확인.

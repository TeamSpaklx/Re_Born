# AI 코멘트 도착 기기 알림 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** AI 코멘트가 도착했을 때 사용자가 앱을 보고 있지 않으면 기기 알림(로컬 알림)을 띄우고, 누르면 그 일기 상세가 열리게 한다. 개발용 항목으로 바로 시험할 수 있게 한다.

**Architecture:** 서버 푸시(FCM/APNs) 없이 이미 쓰는 `flutter_local_notifications`의 즉시·예약 알림을 쓴다. `NotificationService`에 "AI 코멘트 알림 보내기"와 "알림 탭 → 일기 id" 통로를 더하고, `RecordActions._announce`가 앱이 앞에 없을 때만 그 알림을 부른다(앞에 있으면 지금처럼 앱 안 토스트). 앱을 감싸는 위젯이 탭 이벤트를 받아 `AppRoutes.recordDetail(id)`로 이동한다.

**Tech Stack:** Flutter, Riverpod, go_router, `flutter_local_notifications` ^22.3.2(이미 있음, 새 패키지 없음).

**Spec:** `docs/SPEC.md` F-10(푸시 알림) + 사용자 요청(2026-12-05): "AI 코멘트 알림이 기기 푸시 알림으로 테스트로 뜨면 좋겠다", "기록 완료 시에도 푸시 알림 어때?"

## 범위 결정

- **넣는 것:** AI 코멘트 도착 기기 알림(앱이 앞에 없을 때), 알림 탭 → 일기 상세, 개발용 "10초 뒤 AI 코멘트 알림" 항목, AI 코멘트 알림을 켤 때 권한 요청.
- **넣지 않는 것: 기록 완료 알림.** 기록 완료는 사용자가 방금 앱 안에서 한 일이고, 저장 직후 결과 화면이 이미 보여 준다. 자기 행동을 기기 알림으로 다시 알리면 소음이 되고 알림을 끄게 만든다(F-10 "하루 최대 2회(제안)"와도 맞지 않음). 기기 알림은 "사용자가 없을 때 생긴 일"(코멘트 도착)에만 쓴다.
- **넣지 않는 것: 앱이 완전히 꺼진 뒤 오는 서버 푸시.** 앱 안 저장소가 메모리라 서버가 없고, 프로젝트 규칙상 Firebase(FCM)를 쓰지 않는다. 백엔드가 생기면 APNs/다른 경로로 별도 작업.

## Global Constraints

- 알림 문구에 일기·코멘트 내용을 넣지 않는다(SPEC F-10 "알림에 일기 내용은 넣지 않음", "잠금 화면에 민감 내용이 보이지 않게 일반 문구", DESIGN_SYSTEM 9장).
- 정해진 문구: 제목 `AI 코멘트가 도착했어요`, 본문 `방금 남긴 기록에 코멘트를 달았어요. 눌러서 읽어 보세요.`
- 설정 `notifications.aiComment`가 꺼져 있거나 OS 권한이 없으면 보내지 않는다(F-10 "발송 건너뜀, 앱 안 알림 목록으로만 확인").
- 새 패키지를 추가하지 않는다(TECH_STACK.md). Firebase 금지.
- 안드로이드는 새 채널 `ai_comment_v1`(이름 `AI 코멘트`, 설명 `AI 코멘트가 도착하면 알려 줘요.`, 기존 알림음 `reborn_notification`). iOS는 기존 `reborn_notification.wav`.
- 개발용 항목은 `kDebugMode`에서만 보인다(기존 테스트 알림 항목과 같은 묶음).
- 화면 코드는 `context.colors`·`AppTextStyles`·`showAppToast` 등 공통 컴포넌트만 쓴다(AGENTS.md UI 규칙).
- 브랜치 `feat/ai-comment-device-notification`(`frontend-integration`에서). 커밋 한국어 + `feat:`/`test:`/`docs:`, AI 도구 표기 없음. PR은 요청 시.

## Review Focus

- **앱이 꺼진 상태에서 알림을 눌러 실행(콜드 스타트):** 메모리 저장소라 그 일기가 없을 수 있다 → 상세 화면의 "기록을 찾을 수 없어요" 상태가 나와야지 오류·빈 화면이면 안 된다. Task 3 테스트로 고정.
- **같은 일기 코멘트가 다시 도착(재분석):** 알림이 두 개 쌓이지 않고 같은 id로 바뀐다. Task 1 테스트로 고정.
- **AI 코멘트 알림을 끈 뒤 도착:** 기기 알림이 없다. Task 2 테스트로 고정.
- **앱이 앞에 있을 때 도착:** 기기 알림 없이 기존 토스트만(중복 알림 금지). Task 2 테스트로 고정.
- **로그인 화면·잠금 화면 위에서 탭:** 이동은 잠금 해제 뒤 라우터 리다이렉트 규칙을 따른다(직접 우회하지 않음). 테스트 대신 시뮬레이터에서 확인.

---

### Task 1: NotificationService에 AI 코멘트 알림과 탭 통로 추가

**Files:**
- Modify: `lib/core/platform/notification_service.dart`
- Modify: `test/helpers/fakes.dart` (`FakeNotificationService`)
- Test: `test/core/platform/notification_service_test.dart` (새 파일, 순수 함수만)

**Interfaces:**
- Produces (인터페이스 `NotificationService`에 추가):
  - `Future<void> showAiCommentNotification({required String entryId, Duration delay = Duration.zero})`
  - `Stream<String> get openedEntryIds` — 알림을 눌러 앱이 열릴 때 그 일기 id.
  - `Future<String?> launchEntryId()` — 알림을 눌러 앱이 처음 켜졌으면 그 일기 id, 아니면 null.
- Produces (top-level 순수 함수, 같은 파일):
  - `int aiCommentNotificationId(String entryId)` → `1000 + (entryId.hashCode & 0x7fff)` (리마인드 1, 테스트 99와 겹치지 않음, 같은 일기는 같은 id).
  - `String aiCommentPayload(String entryId)` → `'entry:$entryId'`
  - `String? entryIdFromPayload(String? payload)` → `'entry:'`로 시작하면 나머지, 아니면 null(빈 id도 null).
- Fake: `final aiCommentNotifications = <({String entryId, Duration delay})>[]`, `final openedController = StreamController<String>.broadcast()`, `String? launchId`.

- [ ] **Step 1: 실패하는 테스트** (`notification_service_test.dart`)

```dart
test('payload는 entry:<id>이고 되돌릴 수 있다', () {
  expect(aiCommentPayload('e1'), 'entry:e1');
  expect(entryIdFromPayload('entry:e1'), 'e1');
  expect(entryIdFromPayload('entry:'), isNull);
  expect(entryIdFromPayload('reminder'), isNull);
  expect(entryIdFromPayload(null), isNull);
});

test('같은 일기는 같은 알림 id(다시 오면 바뀜), 리마인드·테스트 id와 안 겹친다', () {
  expect(aiCommentNotificationId('e1'), aiCommentNotificationId('e1'));
  for (final id in ['e1', 'abc', '']) {
    expect(aiCommentNotificationId(id), inInclusiveRange(1000, 1000 + 0x7fff));
  }
});
```

- [ ] **Step 2:** `flutter test test/core/platform/notification_service_test.dart` → Expected: FAIL (함수 없음).
- [ ] **Step 3:** 함수 3개와 인터페이스 메서드를 넣는다. `LocalNotificationService`:
  - `_init`에서 `initialize(onDidReceiveNotificationResponse: (r) { final id = entryIdFromPayload(r.payload); if (id != null) _opened.add(id); })`, `_opened`는 `StreamController<String>.broadcast()`.
  - `launchEntryId`: `_init` 뒤 `getNotificationAppLaunchDetails()`에서 `didNotificationLaunchApp`이면 `entryIdFromPayload(details.notificationResponse?.payload)`.
  - `showAiCommentNotification`: 테스트 알림과 같은 방식(`delay`가 0이면 `show`, 아니면 `zonedSchedule`), id `aiCommentNotificationId`, payload `aiCommentPayload`, Global Constraints의 문구, 새 채널 `ai_comment_v1`의 `NotificationDetails`. 모두 `_safe`로 감싼다.
  - 클래스 주석의 "서버·FCM 푸시는 쓰지 않는다"는 유지, "기록 리마인드" 뒤에 "AI 코멘트 도착 알림" 추가.
- [ ] **Step 4:** Fake에 같은 메서드를 기록용으로 구현. `flutter test test/core/platform` → PASS, `flutter analyze` 새 error/warning 0.
- [ ] **Step 5:** Commit `feat: 알림 서비스에 AI 코멘트 기기 알림과 탭 이동 통로 추가`

### Task 2: 코멘트 도착 시 앱이 앞에 없으면 기기 알림

**Files:**
- Modify: `lib/features/entries/presentation/entries_providers.dart` (`RecordActions._announce`)
- Create: `lib/core/platform/app_foreground.dart`
- Test: `test/features/notifications/ai_comment_device_notification_test.dart` (새 파일)

**Interfaces:**
- Consumes: Task 1 `showAiCommentNotification`, `hasPermission`.
- Produces: `final appInForegroundProvider = Provider<bool Function()>((_) => () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);` (테스트에서 `() => false`로 바꿔 끼운다)

- [ ] **Step 1: 실패하는 테스트** — `ProviderContainer`에 `FakeNotificationService(allowed: true)`(권한 요청 1회 해 둔 상태), `FakeAiCommentService(delay: Duration.zero)`, `appInForegroundProvider` 덮어쓰기. `recordActionsProvider`로 일기를 저장하고 코멘트 도착까지 기다린다.

```dart
test('앱이 뒤에 있으면 코멘트 도착 때 그 일기로 기기 알림을 보낸다', ...);
  // expect(fake.aiCommentNotifications.single.entryId, savedId);
  // expect(fake.aiCommentNotifications.single.delay, Duration.zero);
test('앱이 앞에 있으면 기기 알림을 보내지 않는다(토스트만)', ...);
  // expect(fake.aiCommentNotifications, isEmpty);
test('AI 코멘트 알림을 끄면 뒤에 있어도 보내지 않는다', ...);
test('OS 권한이 없으면 보내지 않는다', ...);
test('분석이 실패해 코멘트가 없으면 보내지 않는다', ...);
```

- [ ] **Step 2:** `flutter test test/features/notifications/ai_comment_device_notification_test.dart` → Expected: 첫 테스트 FAIL(알림 0개). 나머지 네 개는 지금도 PASS한다(보내는 코드가 없으니까). 이 넷은 Step 3 뒤 조건을 빠뜨리면 FAIL하는 회귀 방지용이다.
- [ ] **Step 3:** `_announce`가 `done`일 때 기존 `arrived` 뒤에 `unawaited(_notifyDevice(result.id))`. `_notifyDevice`: `appInForeground()`면 끝, 설정 `notifications.aiComment` 꺼져 있으면 끝, `hasPermission()` false면 끝, 아니면 `showAiCommentNotification(entryId: id)`. 실패는 삼킨다(알림 실패가 저장 흐름을 깨면 안 됨).
- [ ] **Step 4:** 새 테스트 + `flutter test` 전체 → PASS.
- [ ] **Step 5:** Commit `feat: 앱을 보고 있지 않을 때 AI 코멘트 도착을 기기 알림으로`

### Task 3: 알림을 누르면 일기 상세로 이동

**Files:**
- Create: `lib/features/notifications/presentation/notification_tap_router.dart`
- Modify: `lib/app/app.dart` (라우터 위를 `NotificationTapRouter`로 감쌈)
- Test: `test/features/notifications/notifications_flow_test.dart`

**Interfaces:**
- Consumes: Task 1 `openedEntryIds`, `launchEntryId`, `routerProvider`, `AppRoutes.recordDetail`.
- Produces: `class NotificationTapRouter extends ConsumerStatefulWidget { const NotificationTapRouter({super.key, required this.child}); }` — `initState`에서 `launchEntryId()`가 id를 주면 첫 프레임 뒤 한 번 push, `openedEntryIds`를 구독해 받을 때마다 `ref.read(routerProvider).push(AppRoutes.recordDetail(id))`, `dispose`에서 구독 해제.

- [ ] **Step 1: 실패하는 테스트** (기존 `notifications_flow_test.dart`의 앱 띄우는 헬퍼 사용)

```dart
testWidgets('기기 알림을 누르면 그 일기 상세가 열린다', ...);
  // fake.openedController.add(entryIdWithFeedback); await tester.pumpAndSettle();
  // expect(find.byType(RecordDetailScreen), findsOneWidget); expect(find.byKey(const Key('entry-score')), findsOneWidget);
testWidgets('알림으로 앱이 켜졌으면 첫 화면 뒤 그 일기 상세가 열린다', ...);
  // fake.launchId = entryIdWithFeedback; 앱을 띄운 뒤 상세가 보인다.
testWidgets('없는 일기 알림을 누르면 상세의 찾을 수 없음 상태가 나온다', ...);
  // fake.openedController.add('missing'); expect(find.text('기록을 찾을 수 없어요'), findsOneWidget); (상세 화면의 기존 빈 상태)
```

- [ ] **Step 2:** 해당 테스트 → Expected: FAIL(이동 없음).
- [ ] **Step 3:** 위젯 구현, `app.dart`에서 `MaterialApp.router`를 감싼다. 잠금 화면·로그인 리다이렉트는 라우터에 맡긴다(직접 우회 금지).
- [ ] **Step 4:** `flutter test` 전체 → PASS.
- [ ] **Step 5:** Commit `feat: AI 코멘트 기기 알림을 누르면 그 일기 상세로 이동`

### Task 4: 알림 설정 화면(권한 요청·개발용 항목·안내 문구)과 문서

**Files:**
- Modify: `lib/features/notifications/presentation/notification_settings_screen.dart`
- Modify: `lib/features/settings/presentation/settings_providers.dart` (`SettingsActions`)
- Modify: `docs/DESIGN_SYSTEM.md`(알림 문단), `docs/FRONTEND.md`(알림 흐름이 적힌 곳)
- Test: `test/features/notifications/notifications_flow_test.dart`

**Interfaces:**
- Consumes: Task 1 `showAiCommentNotification`, `requestPermission`.
- Produces: `Future<bool> SettingsActions.setAiComment(bool on)` — 저장하고, 켤 때 `requestPermission()` 결과를 돌려준다(끌 때는 true). 거부돼도 설정은 켜진 채(앱 안 목록은 계속).

- [ ] **Step 1: 실패하는 테스트**

```dart
testWidgets('AI 코멘트 알림을 켜면 권한을 묻고, 거부되면 앱 안에서만 알린다고 안내한다', ...);
  // FakeNotificationService(allowed: false); 끄고 다시 켬
  // expect(fake.permissionRequests, 1);
  // expect(find.text('기기 알림 권한이 꺼져 있어 앱 안에서만 알려 드려요.'), findsOneWidget);
  // 설정 aiComment == true
testWidgets('개발용: 10초 뒤 AI 코멘트 알림은 코멘트가 달린 가장 최근 일기로 예약한다', ...);
  // tap Key('notify-test-ai-comment')
  // expect(fake.aiCommentNotifications.single, (entryId: 최신 코멘트 일기 id, delay: Duration(seconds: 10)));
  // expect(find.text('10초 안에 홈 화면으로 나가 보세요.'), findsOneWidget);
testWidgets('개발용: 코멘트가 달린 기록이 없으면 보내지 않고 안내한다', ...);
  // 일기 전체 삭제 뒤 tap → find.text('코멘트가 달린 기록이 없어요.')
testWidgets('안내 문구가 기기 알림 동작을 설명한다', ...);
  // find.text('AI 코멘트는 앱을 보고 있지 않을 때 기기 알림으로도 알려 드려요. 앱이 꺼져 있을 때 오는 알림은 준비 중이에요.')
```

- [ ] **Step 2:** → Expected: FAIL.
- [ ] **Step 3:** 토글 `onChanged`를 `setAiComment`로 바꾸고 거부 시 위 토스트. 개발용 묶음에 세 번째 행 `SettingsRow.link(key: Key('notify-test-ai-comment'), title: '10초 뒤 AI 코멘트 알림 (개발용)')` — 기존 `_sendTest`처럼 권한 먼저 확인(거부 시 기존 권한 토스트), `entriesProvider`에서 `feedback`이 있는 일기 중 `feedback.createdAt`이 가장 늦은 것. 안내 문구 교체.
- [ ] **Step 4:** `flutter test` 전체, `flutter analyze` → PASS / 새 error·warning 0.
- [ ] **Step 5:** 문서: DESIGN_SYSTEM·FRONTEND에 "AI 코멘트 도착: 앱이 앞에 있으면 토스트, 뒤에 있으면 기기 알림(일반 문구, 탭 → 상세). 기록 완료 알림은 두지 않음(사용자 결정 근거)" 추가. Commit `feat: 알림 설정에서 AI 코멘트 알림 권한 요청과 개발용 시험 항목` (문서 포함).
- [ ] **Step 6:** push, `local/preview-all`에 합쳐 `flutter test` → iOS 시뮬레이터 빌드·실행. 확인: 알림 설정 → "10초 뒤 AI 코멘트 알림" → 홈 화면으로 나감 → 배너 → 누르면 그 일기 상세. 실제 흐름: 기록 저장 직후 바로 홈으로 나가면(가짜 AI 0.8초) 배너가 뜨는지.

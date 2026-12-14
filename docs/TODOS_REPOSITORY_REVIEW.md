# 체크리스트 저장소 연결 검토 (3단계)

기준: `BACKEND_SPEC.md` 5.1·5.3, 첨부 `CODEX_BACKEND_PROMPTS.md` 3단계.
관련 기능: F-04·F-08. 검증: T-05·T-15·T-16·T-17·T-26.
PR #76 병합을 확인한 뒤 최신 main에서 별도 브랜치로 작업했다.

## 변경

- `lib/features/todos/data/supabase_todos_repository.dart`: SDK Gateway와 TodosRepository 구현. 목록을 created_at 내림차순·id 오름차순으로 1000행씩 조회한다.
- `lib/app/data_providers.dart`: 둘러보기가 아니고 Supabase client가 있을 때 서버 저장소를 선택한다. `ref.watch(dataOwnerProvider);`를 유지하여 계정 변경 때 저장소를 재생성한다.
- 기록과 연결한 AI 제안, 직접 만든 항목, 완료 여부·완료 시각·알림 시각을 저장·조회한다. 생성 시 user_id를 보내지 않고 DB의 auth.uid() 기본값을 사용한다.
- 시각은 UTC로 보내고 기기 시각으로 읽는다. 체크 해제·알림 제거 시 done_at/remind_at의 null도 명시적으로 보낸다.
- 수정은 title/done/done_at/remind_at만 보낸다. source/entry_id/created_at은 변경하지 않는다.
- 단일 삭제는 id, 전체 삭제는 SDK 현재 사용자 ID로 제한한다. 로그아웃 상태의 전체 삭제는 요청 전 오류를 던진다.
- 로그인 세션이 없을 때 list는 요청 없이 빈 목록을 반환한다. 로그인 전 둘러보기 전환에서 기존 알림 정리가 서버에 익명 조회를 보내지 않게 한다.
- 실패는 원래 예외로 전달한다. 사용자 응답 캐시·샘플 DB 삽입·새 패키지는 없다.
- 둘러보기와 Supabase client가 없는 테스트는 기존 메모리 저장소를 사용한다. 기존 in-memory 구현과 테스트, 샘플 데이터는 수정하지 않았다.
- 알림 예약 서비스·TodoActions·플랫폼 코드는 수정하지 않았다. 저장소는 DB의 remind_at만 다룬다.

## 추가한 테스트

`test/features/todos/supabase_todos_repository_test.dart`에 가짜 Gateway를 사용한다. 구현 파일이 없는 상태에서 실패를 확인한 뒤 구현했다.

| 테스트 이름 | 확인 사항 |
|---|---|
| 할 일과 기록 연결·완료·알림 시각을 기기 시각으로 읽는다 | 전체 필드와 UTC→기기 시각 |
| 미완료·알림 없음·삭제된 기록의 null 값을 읽는다 | nullable 열과 manual 출처 |
| 빈 목록과 1000행 경계를 넘는 목록을 끝까지 읽는다 | 빈 데이터와 1001행 페이지 조회 |
| 직접 추가는 기본 source와 null 알림을 보내며 user_id·샘플을 보내지 않는다 | 기본 입력과 서버 생성 결과 |
| AI 제안 추가는 기록 ID와 알림 시각을 UTC로 보낸다 | suggestion 출처, entry_id와 시각 저장 |
| 수정은 제목·완료·완료 시각·알림 시각만 보내고 해제 시 null을 보낸다 | 체크 해제·알림 제거와 수정 열 제한 |
| 단일 삭제와 사용자별 전체 삭제·로그아웃 차단 | 현재 사용자 ID와 로그아웃 차단 |
| 로그인 전 알림 정리는 서버 요청 없이 빈 목록을 받는다 | 세션 없는 둘러보기 전환의 익명 조회 방지 |
| 목록·추가·수정·삭제 실패는 원래 예외로 전달한다 | 각 요청 오류 전파 |
| provider는 서버·둘러보기·테스트를 구분하고 계정 변경 때 재생성한다 | 서버/메모리 분기와 계정 재생성 |

## 검증과 한계

- 새 저장소·계정 전환 집중 검증: `00:00 +22: All tests passed!` (새 단위 테스트 10개 포함).
- 전체 `flutter test --reporter expanded`: `00:43 +578: All tests passed!` (exit 0).
- `flutter analyze`: `11 issues found. (ran in 2.7s)` (exit 1). 기존 info 11건, error/warning 및 새 진단 0건. 첨부 문서의 기존 info 허용 기준을 따른다.
- 최초 전체 테스트에서 설정 서버/둘러보기 전환 테스트가 localhost 조회로 실패했다. 세션 없는 list의 조기 반환을 추가하여 알림 코드를 수정하지 않고 해결했다.
- 실제 계정으로 할 일 저장 → 완료 체크 → 앱 재시작 후 유지 → 계정 전환 및 OS 알림 예약은 기기 검증이 필요하다. 운영 DB 쓰기·테스트 데이터 생성은 실행하지 않았다.
- 가짜 Gateway 테스트는 SDK와 실제 Supabase 서버 사이의 통신 성공을 보장하지 않는다.
- AI 코멘트는 기존 FakeAiCommentService이며 4단계에서 함수를 연결한다.

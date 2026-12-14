# 기록 저장소 연결 검토 (2단계)

기준: `BACKEND_SPEC.md` 5.1·5.2, 첨부 `CODEX_BACKEND_PROMPTS.md` 2단계.
관련 기능: F-03·F-05·F-08, 검증: T-05·T-10·T-14·T-18·T-19·T-36.

## 선행 확인

2026-12-15(KST)에 PR #75의 병합과 운영 DB의 1단계 반영을 Supabase MCP 읽기 전용 조회로 확인했다. 세 테이블의 user_id 기본값, 추가 열, FK·CHECK·미래 시각 트리거, RLS 및 본인 CRUD 정책을 확인했다. authenticated는 CRUD만 가지며 anon/PUBLIC 테이블 권한은 없다.

## 구현

- `lib/features/entries/data/supabase_entries_repository.dart`: SDK 접근 Gateway와 EntriesRepository 구현.
- `lib/app/data_providers.dart`: 둘러보기가 아니고 Supabase client가 있으면 서버 저장소 사용. 클라이언트 없는 테스트는 기존 샘플, 둘러보기는 빈 메모리 저장소 사용.
- `ref.watch(dataOwnerProvider);`를 유지하여 계정 변경 때 저장소를 재생성한다. 저장소는 사용자 응답을 캐시하지 않는다.
- 목록은 created_at 내림차순·id 오름차순으로 1000행씩 끝까지 읽는다. 단일 조회는 AI 코멘트를 함께 읽고 UUID가 아닌 예전 알림 ID는 null로 처리한다.
- create는 user_id를 보내지 않고 DB 기본값을 쓴다. 서버 저장소 생성 시 샘플 기록을 DB에 넣지 않는다.
- 모든 시각은 UTC로 보내고 기기 시각으로 읽는다.
- update는 코멘트가 있으면 먼저 upsert한 뒤 기록을 수정한다. 코멘트가 없으면 기록 수정 후 이전 코멘트를 지운다. 요인 이름 변경으로 전달된 코멘트는 보존한다.
- deleteAll은 SDK의 현재 사용자 ID로 필터링한다. 로그아웃 상태에서는 전체 삭제 요청을 보내지 않는다.
- 네트워크·DB 오류는 원래 예외 그대로 호출 화면으로 전달한다. 새 의존성은 추가하지 않는다.

## 추가한 테스트

`test/features/entries/supabase_entries_repository_test.dart`에 가짜 Gateway를 사용한다. 먼저 구현 파일이 없어 실패하는 것을 확인한 뒤 구현했다.

| 테스트 이름 | 확인 사항 |
|---|---|
| joined feedback와 분석 결과를 읽고 UTC를 기기 시각으로 바꾼다 | 필드·enum·시각 역직렬화 |
| 기록 없음·분석 없음·피드백 없음·예전 알림 ID를 처리한다 | nullable 결과와 구형 ID |
| 1000행을 넘어도 페이지 끝까지 읽고 빈 목록도 처리한다 | 페이지 경계와 빈 목록 |
| 새 기록은 UTC와 enum 이름으로 보내며 user_id·샘플을 보내지 않는다 | INSERT와 pending 결과 |
| 요인 이름 수정은 feedback을 먼저 upsert하고 분석·코멘트를 보존한다 | 코멘트 보존과 저장 순서 |
| 분석을 초기화하면 기록 수정 뒤 예전 feedback을 삭제한다 | 수정 후 재분석 초기화 |
| 삭제는 id로, 전체 삭제는 현재 사용자로 제한한다 | 단일·전체 삭제, 사용자 전환, 로그아웃 |
| 각 요청 실패를 숨기지 않고 원래 예외로 전달한다 | 조회·생성·수정·삭제 오류 전달 |
| provider는 서버·둘러보기·테스트 저장소를 구분하고 계정 변경 때 재생성한다 | Provider 선택, 계정별 재생성, 둘러보기 빈 상태 |

## 검증과 한계

- 새 단위 테스트: `00:02 +9: All tests passed!`.
- 전체 `flutter test --reporter expanded`: `00:43 +568: All tests passed!` (exit 0).
- `flutter analyze`: `11 issues found. (ran in 4.7s)` (exit 1). 기존 info 11건, error/warning 및 새 진단 0건. 첨부 문서의 기존 info 허용 기준을 따른다.
- 운영 데이터 쓰기는 실행하지 않았다. 실제 앱에서 로그인 → 기록 저장 → 앱 재시작 후 유지 → 계정 전환 확인은 별도 기기 검증이 필요하다.
- 5.2 명세대로 기록·AI 코멘트 저장은 여러 요청이다. 중간 실패 시 예외를 전달하며 다시 분석으로 복구한다. 단일 DB 트랜잭션을 보장하지 않는다.
- 체크리스트 저장소와 AI 함수는 각각 3·4단계에서 진행한다. 현재 AI 코멘트는 기존 FakeAiCommentService를 계속 사용한다.
- SDK 조회·범위 API는 [select](https://supabase.com/docs/reference/dart/select)와 [range](https://supabase.com/docs/reference/dart/range) 공식 문서를 참고했다.

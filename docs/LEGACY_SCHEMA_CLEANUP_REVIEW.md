# 예전 백엔드 스키마 정리 검토 (5단계)

기준: `BACKEND_SPEC.md` 7장 "지울 것"의 백엔드 팀원 SQL, 첨부 `CODEX_BACKEND_PROMPTS.md` 5단계.
관련 기능: F-03·F-04·F-05·F-08. 회귀 확인: T-05·T-10·T-15·T-19·T-26·T-35 (현행 구조 기준).

## 선행 확인과 범위

- PR #78 병합 뒤 최신 main에서 `chore/legacy-schema-cleanup` 브랜치로 작업했다.
- 2026-12-15(KST), 사용자가 people·diary CSV 백업과 팀 확인 완료를 알렸다. 백업 파일 내용 자체는 이 작업에서 열람하지 않았다.
- Supabase MCP는 메타데이터와 행 개수만 조회했다. 운영 DB 쓰기·마이그레이션 적용은 하지 않았다.
- 파일: `supabase/migrations/20261214200511_cleanup_legacy_backend_schema.sql`.
- 삭제할 열: entries.person_id, todos.person_id, todos.insight_id.
- 삭제할 테이블: index_history, insights, people, diary.
- profiles 열 정리는 계정 담당 범위라 포함하지 않는다. 앱·Auth·Storage·Edge Function도 변경하지 않는다.

## 운영 DB 의존성 조회 결과

PostgreSQL pg_depend의 테이블/열 참조, pg_policies, 사용자 함수 본문(prosrc)을 조회했다. 일기 본문 등 사용자 데이터는 읽지 않았다.

| 종류 | 확인한 참조 | 처리 |
|---|---|---|
| 유지 테이블의 외래 키 | entries_person_id_fkey, todos_person_id_fkey, todos_insight_id_fkey | 해당 예전 열을 먼저 제거하면 FK도 제거됨 |
| 예전 테이블 내부 외래 키 | index_history_person_id_fkey, insights_person_id_fkey | 네 테이블을 한 DROP 문에 지정해 내부 참조와 함께 제거 |
| 유지 테이블의 예전 인덱스 | entries_user_id_person_id_created_at_idx | person_id 열 제거로 자동 제거 |
| 예전 테이블 인덱스·제약 | people의 PK·이름 유일성·CHECK, insights/index_history PK·CHECK·인덱스, diary PK 등 | 소유 테이블과 함께 제거 |
| 정책 | people_owner_all, index_history_owner_all, insights_owner_all | 소유 테이블과 함께 제거. diary 정책은 조회되지 않음 |
| 뷰 | 삭제 대상에 대한 카탈로그 의존성 없음 | 추가 삭제 없음 |
| 함수 | 카탈로그 직접 의존성 및 함수 본문의 대상 이름 참조 없음 | 추가 삭제 없음 |
| 내부 객체 | 테이블 행 타입, TOAST, 열 기본값 | PostgreSQL이 소유 객체와 함께 처리 |
| 현재 데이터 개수 | people 2, diary 10, index_history 0, insights 0 | 적용하면 이 테이블들의 데이터가 삭제됨 |

카탈로그 조회는 외부 서비스나 문자열을 조합하는 동적 SQL의 참조까지 증명하지 않는다. 적용 전에 예전 서버(7c72201)가 중지돼 있고 백업 후 새 데이터가 추가되지 않았는지 확인해야 한다.

## SQL 동작

1. BEGIN으로 전체 변경을 묶는다.
2. 현재 테이블의 예전 연결 열 3개와 그 열에 속한 FK·인덱스를 제거한다.
3. 예전 테이블 4개를 하나의 DROP TABLE로 제거한다.
4. CASCADE 없이 RESTRICT를 사용해 예상하지 못한 외부 참조가 있으면 실패시킨다.
5. 모두 성공할 때만 COMMIT하며, 오류가 나면 전체 트랜잭션을 취소한다.

이 파일을 **적용하면** people 2행·diary 10행 및 예전 연결 열 값이 사라진다(조회 시점 기준). 현재 entries/todos 행과 ai_feedback/profiles 데이터는 유지한다. 되돌릴 때는 CSV 등 백업으로 복원해야 한다. 이 PR 병합 자체는 DB 적용이 아니다.

## 검증

Flutter 필수 검사: `flutter test --reporter expanded`는 `00:53 +590: All tests passed!` (exit 0). `flutter analyze`는 `11 issues found. (ran in 6.8s)` (exit 1)이며 기존 info 11건, error/warning·새 진단 0건이다. 첨부 작업 지침의 기존 info 허용 기준을 따른다. Dart 변경은 없다.

`supabase/tests/check_legacy_cleanup.cjs`는 임시 PGlite 0.3.14에서 기반 스키마와 1단계 마이그레이션을 적용하고, 서로 연결된 예전 데이터와 보존할 현재 데이터를 만든다. diary는 전체 테이블 DROP의 검증을 위한 최소 구조와 가상 10행을 사용한다. 운영 레코드를 복사하지 않는다.

- 정리 후 네 테이블·예전 열·인덱스 제거 확인.
- entries/todos/ai_feedback/profiles/auth.users의 보존 필드 전체 스냅샷과 정책·RLS 비교.
- 두 번째 실행이 현재 데이터에 영향을 주지 않는지 확인.
- 정리된 스키마에서 1단계 `entries_schema.sql`의 제약·RLS·소유권·삭제 연쇄 회귀 검사 재사용.
- 별도 DB에 예전 테이블을 참조하는 외부 뷰를 만든 뒤 정리가 2BP01로 차단되고, 앞서 제거한 person_id와 diary 가상 10행이 롤백으로 유지되는지 확인.

출력:

```text
PASS: cleanup removes only legacy objects, preserves current rows/RLS, supports re-run, and passes schema regressions.
PASS: unexpected external view blocks DROP and rolls back earlier column removals and legacy data loss.
```

재현 명령(검증용 패키지는 임시 폴더에만 설치):

```powershell
$cleanupCheckDir = Join-Path $env:TEMP 'reborn-schema-check'
New-Item -ItemType Directory -Force -Path $cleanupCheckDir | Out-Null
npm.cmd install --prefix $cleanupCheckDir --no-save --package-lock=false @electric-sql/pglite@0.3.14
node supabase/tests/check_legacy_cleanup.cjs (Join-Path $cleanupCheckDir 'node_modules/@electric-sql/pglite')
```

## 사람이 적용할 순서

1. 팀 리뷰·승인 1명 후 PR을 병합한다.
2. 백업 파일과 최신 행 개수, 예전 서버 중지, 새 외부 참조 유무를 적용 직전에 재확인한다.
3. Supabase 프로젝트 Re_Born의 SQL Editor에서 파일 **전체 트랜잭션**을 검토하고 실행한다. 일부 문장만 따로 실행하지 않는다.
4. 실패하면 세션에 열린 트랜잭션이 남지 않도록 ROLLBACK하고 원인을 확인한다. CASCADE를 추가해서 우회하지 않는다.
5. 아래 조회와 앱의 기록·체크리스트 저장/재조회·계정 전환으로 결과를 확인한다.

```sql
select to_regclass('public.people'), to_regclass('public.diary'),
       to_regclass('public.index_history'), to_regclass('public.insights');
-- 모두 null이어야 함.
select table_name, column_name
from information_schema.columns
where table_schema = 'public' and
  ((table_name = 'entries' and column_name = 'person_id') or
   (table_name = 'todos' and column_name in ('person_id', 'insight_id')));
-- 0행이어야 함.
```

AI 함수 배포는 별도 절차다. 이 정리는 ai-comment를 배포하지 않으며 키 설정도 변경하지 않는다.

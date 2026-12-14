# 기록·AI 코멘트·체크리스트 스키마 검토 (1단계)

기준: `docs/BACKEND_SPEC.md` 4장 공통 규칙, 4.3~4.5, 7장.
첨부 `CODEX_BACKEND_PROMPTS.md`의 1단계만 구현한다.
관련 기능: F-03, F-04, F-05, F-08. 관련 검증: T-05, T-10~T-12, T-15~T-16, T-19, T-26, T-35, T-36.
기존 SPEC의 인물·관계 지수 및 서버 HTTP 상태 관련 테스트 표현은 0장과 BACKEND_SPEC의 현재 구조를 기준으로 해석한다.

## 운영 DB 조회 결과

2026-12-15(KST), Supabase MCP로 프로젝트 `Re_Born` (`cblolxoebahefwbyhoqe`)의 메타데이터와 행 개수만 읽었다. 프로젝트는 ACTIVE_HEALTHY였다. 운영 SQL 쓰기와 마이그레이션 적용은 하지 않았다.

| 항목 | 조회한 운영 DB | 작성한 SQL |
|---|---|---|
| 감정 | joy, gratitude, excitement, calm, hurt, anxiety, anger, sadness | joy, sadness, neutral, anger, anxiety, love, excited |
| 강도·점수 | 1~3, −3~3 | 1~5, −5~5 |
| entries.factors | 없음 | text[], NOT NULL, 기본 빈 배열, 최대 5개 |
| entries.created_at | now() 기본값, 미래 검사 없음 | 기존 기본값 유지, INSERT/UPDATE 트리거로 서버 시각보다 5분 초과 미래 거절 |
| ai_feedback | 없음 | 기록별 1행, 기록·계정 삭제 cascade, 제안 최대 10개·각 1~100자 |
| todos.entry_id / remind_at | 없음 | nullable UUID FK(기록 삭제 시 null), nullable timestamptz |
| user_id | entries/todos 기본값 없음, auth.users FK cascade 있음 | 세 테이블 모두 auth.uid() 기본값, 기존 FK 유지 |
| RLS | entries/todos 활성, owner_all 정책의 대상 public | 세 테이블 활성, authenticated 대상 본인 행의 CRUD 정책 각각 생성 |
| 권한 | anon/authenticated에 TRUNCATE 등 전체 권한 | PUBLIC·anon 권한 회수, authenticated는 SELECT/INSERT/UPDATE/DELETE만 부여 |
| 인덱스 | entries(user_id, created_at DESC) 존재 | 유지, ai_feedback.user_id·todos.entry_id 인덱스 추가 |
| 데이터 | entries 0행, todos 0행 | 행 삭제·변환 없음 |

## SQL 설명

1. 앱이 사용하는 감정 7종과 강도·점수 범위로 기록 제약을 바꾼다.
2. 기록 요인, AI 코멘트 테이블, 체크리스트의 기록 연결·알림 시각을 추가한다.
3. 로그인한 사용자의 ID가 자동으로 채워지고, 본인의 행만 읽고 쓸 수 있다.
4. 미래 시각과 잘못된 AI 제안을 거절하고, 타인의 기록에 AI 코멘트를 연결하지 못하게 한다.
5. 기록 삭제 시 AI 코멘트는 함께 지우고, 체크리스트는 기록 연결만 비운다.

## 데이터와 적용 순서

- 파일: `supabase/migrations/20261214192159_align_entries_feedback_todos.sql`.
- 전체를 하나의 트랜잭션으로 실행한다. 기존 데이터의 자동 수정·삭제는 없다.
- 조회 시점에 entries/todos는 비어 있다. 적용 직전에 다시 확인한다. 그 사이 기존 감정 값의 기록이 생겼다면 새 CHECK 추가가 실패하며 트랜잭션이 취소된다. 데이터를 자동 치환하지 않는다.
- `people`, `diary`, `index_history`, `insights`, 기존 person_id/insight_id는 이 단계에서 삭제하지 않는다.
- profiles, avatars, 계정 구현과 앱 저장소는 수정하지 않는다.
- 팀 리뷰·PR 승인 1명·병합 후 사람이 Supabase SQL Editor에서 파일을 검토하여 적용한다. CLI로 임의 배포하지 않는다.
- 적용 후 MCP로 열·제약·정책을 재확인한 뒤 2단계 EntriesRepository를 시작한다. 이 단계만으로 앱 기록 저장소가 DB로 바뀌지는 않는다.

## 검증 결과와 재현

- `flutter test`: `01:20 +559: All tests passed!` (exit 0).
- `flutter analyze`: `11 issues found. (ran in 120.9s)` (exit 1). 모두 기존 Dart 파일의 info이며 error/warning은 0건이다. Dart 파일 변경은 없다. 기존 info를 허용하는 첨부 문서 규칙에 따라 결과를 그대로 남긴다.
- SQL: PGlite 0.3.14의 임시 PostgreSQL에서 기존 마이그레이션으로 기반 스키마를 만들고, 운영 DB에서 확인한 예전 감정 CHECK와 권한을 재현한 뒤 새 SQL을 적용했다.
- `supabase/tests/entries_schema.sql`: 감정 7종, 강도·점수 경계, 본문·요인·제안·제목 제약, user_id 기본값, 미래 INSERT/UPDATE, 계정 간 조회·수정·삭제 차단, AI 기록 소유권, cascade/set null, anon 접근 및 authenticated TRUNCATE 차단을 검증한다.
- SQL 검증 출력: `PASS: migration applied to legacy fixture; constraints, defaults, RLS, ownership, cascades, and anon/TRUNCATE denial verified.`
- Auth는 두 가상 계정과 auth.uid() 함수로 재현했다. 실제 Supabase Auth·PostgREST 통합 검증은 운영 적용 후 별도로 필요하다.

재현 명령(저장소 루트, PowerShell; 검증용 패키지는 임시 폴더에만 설치):

```powershell
$schemaCheckDir = Join-Path $env:TEMP 'reborn-schema-check'
New-Item -ItemType Directory -Force -Path $schemaCheckDir | Out-Null
npm.cmd install --prefix $schemaCheckDir --no-save --package-lock=false @electric-sql/pglite@0.3.14
node supabase/tests/check_entries_schema.cjs (Join-Path $schemaCheckDir 'node_modules/@electric-sql/pglite')
```

RLS 정책과 UPDATE의 USING/WITH CHECK는 [Supabase 공식 문서](https://supabase.com/docs/guides/database/postgres/row-level-security)를 확인했다.

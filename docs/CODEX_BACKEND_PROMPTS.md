# Codex로 백엔드 팀원 파트 만들기

`docs/BACKEND_SPEC.md`의 백엔드 팀원 파트(11장 6·7번)를 Codex에게 맡길 때 쓰는 순서와 프롬프트입니다. Codex는 저장소의 `AGENTS.md`를 자동으로 읽으므로 규칙을 프롬프트에 다시 쓰지 않습니다.

## 0. 준비 (한 번만)

1. **단계마다** `main`을 받고 새 브랜치에서 시작합니다. 앞 단계 PR이 병합된 뒤에 다음 단계를 시작합니다.

   ```sh
   git switch main && git pull
   git switch -c feat/entries-schema   # 단계마다 이름을 바꿉니다 (예: feat/entries-repository)
   ```

2. Codex에 Supabase를 **읽기 전용**으로 연결합니다. 먼저 이미 연결된 것이 있는지 봅니다.

   ```sh
   codex mcp list
   ```

   Supabase가 이미 있으면 지우고 다시 연결합니다. 기존 연결은 운영 DB에 쓰기까지 될 수 있습니다. 이름이 `supabase`가 아니면 목록에 나온 이름으로 지웁니다.

   ```sh
   codex mcp remove supabase
   codex mcp add supabase --url "https://mcp.supabase.com/mcp?project_ref=cblolxoebahefwbyhoqe&read_only=true"
   ```

   처음 연결하면 브라우저에서 Supabase 로그인을 합니다.

   읽기 전용이라 Codex가 운영 DB를 바꾸지 못합니다. DB 변경은 1·5단계에서 Codex가 만든 파일을 사람이 확인하고 적용합니다.

3. 승인 모드는 기본값(명령 실행 전에 물어보기)으로 둡니다. `--full-auto`나 "모두 허용"은 쓰지 않습니다.

## 규칙 (사람이 지킬 것)

- **한 번에 한 단계만** 시킵니다. 한 단계 = 브랜치 하나 = PR 하나입니다.
- Codex가 단계마다 커밋, push, PR(Open 상태)까지 합니다. 병합은 친구가 diff를 보고 승인 1명을 받은 뒤 합니다.
- Codex가 "끝났다"고 하면 결과를 그대로 믿지 말고 `flutter analyze`, `flutter test` 출력과 `git diff`를 직접 봅니다.
- **OpenAI 키는 절대로 Codex에 붙여넣지 않습니다.** secret 키도 마찬가지입니다. 키는 Supabase 대시보드 → Edge Functions → Secrets에 직접 넣습니다.
- `people`(2행), `diary`(10행) 삭제는 **되돌릴 수 없습니다.** 내보내기를 먼저 하고 팀에 확인받은 뒤 지웁니다.
- 이해가 안 되는 코드가 나오면 Codex에게 "이 부분을 처음 배우는 사람에게 설명해 줘"라고 물어봅니다. 설명할 수 없는 코드는 올리지 않습니다.
- PR은 `main` 대상입니다(`frontend-integration`에는 서버 코드를 올리지 않습니다).

## 1단계: DB 마이그레이션 파일 만들기

```xml
<task>
docs/BACKEND_SPEC.md 4장 맨 앞의 공통 규칙, 4.3(entries), 4.4(ai_feedback), 4.5(todos)와 7장을 읽고,
운영 DB를 명세에 맞추는 마이그레이션 파일을 supabase/migrations/ 에 만들어 줘.
먼저 Supabase MCP(읽기 전용)로 지금 public 스키마의 entries, todos 구조와 제약을 확인하고,
명세와 다른 점을 표로 정리한 다음 파일을 써.
</task>

<scope>
- entries, ai_feedback, todos 만 다룬다. profiles, avatars, 계정 관련은 건드리지 않는다.
- 모든 테이블의 user_id 기본값을 auth.uid() 로 한다. 지금 DB에는 기본값이 없어서,
  앱이 user_id 없이 insert 하면 실패한다(명세 5.2·5.3 코드는 user_id 를 보내지 않는다).
- 모든 테이블에 RLS를 켜고, authenticated 에게만 본인 user_id 행의 select/insert/update/delete 를 허용한다.
  update 정책에는 using 과 with check 를 둘 다 쓴다. anon 권한은 회수한다.
  지금 있는 entries_owner_all, todos_owner_all 정책(대상이 public)은 이 정책들로 바꾼다.
- 지금 DB의 예전 check 제약(감정 8종, 강도 1~3, 점수 −3~+3)을 명세 값으로 바꾸고,
  빠진 열(entries.factors, todos.entry_id, todos.remind_at)을 추가한다.
- entries.created_at 미래 시각 거절(5분 허용)은 트리거로 만든다.
- ai_feedback 은 추가·수정할 때 그 entry_id 가 본인 기록인지도 검사한다(명세 4.4).
- 예전 테이블 삭제(명세 7장 "지울 것")는 이 파일에 넣지 않는다. 별도 단계에서 한다.
- 파일 이름 버전은 기존 파일보다 뒤인 타임스탬프로 한다.
</scope>

<action_safety>
- 운영 DB에 직접 적용하지 않는다(apply_migration, execute_sql 로 쓰기 금지). 파일만 만든다.
- 키나 비밀 값을 코드와 출력에 쓰지 않는다.
- 파일을 만든 뒤 flutter analyze 와 flutter test 를 실행해 통과하는지 확인한다.
- 검증이 모두 통과하면 지금 작업 브랜치에 커밋하고 push 한 뒤, main 대상 PR을 Open 상태로 만든다(초안 아님).
  PR 본문은 .github/pull_request_template.md 형식으로, 명세 ID와 flutter analyze / flutter test 결과를 적는다.
- main, frontend-integration 에 직접 push 하지 않는다. PR 병합과 승인은 하지 않는다(사람이 한다).
</action_safety>

<output>
1. 지금 DB와 명세의 차이 표
2. 만든 파일 경로
3. 이 SQL이 하는 일을 처음 배우는 사람용으로 5줄 이내 설명
4. 적용하면 사라지거나 바뀌는 데이터가 있는지
</output>
```

→ 결과를 보고 팀에서 확인한 뒤, Supabase 대시보드 SQL Editor에서 사람이 적용합니다. 적용 뒤 Codex에게 "MCP로 테이블 구조가 파일과 같은지 확인해 줘"라고 시킵니다.

## 2단계: `EntriesRepository` 구현

1단계 SQL이 운영 DB에 적용된 뒤에 시작합니다. 안 그러면 앱에서 저장이 실패합니다.

```xml
<task>
docs/BACKEND_SPEC.md 5.1, 5.2 를 따라 lib/features/entries/data/ 에
SupabaseEntriesRepository 를 만들고, lib/app/data_providers.dart 의 entriesRepositoryProvider 가
로그인했을 때 이 구현을 쓰도록 바꿔 줘. 기존 in-memory 구현과 테스트는 그대로 둔다.
</task>

<constraints>
- data_providers.dart 의 `ref.watch(dataOwnerProvider);` 줄은 반드시 남긴다
  (계정을 바꿨을 때 이전 계정 데이터가 보이지 않게 하는 장치).
- 같은 파일의 settingsRepositoryProvider 처럼, 둘러보기가 아니고 supabaseClientProvider 가 있을 때만
  Supabase 구현을 쓴다. 둘러보기와 테스트(클라이언트가 null)는 지금처럼 메모리 저장소를 쓴다.
- 로그인한 사용자는 샘플 데이터 없이 빈 상태에서 시작한다. 샘플을 DB에 넣지 않는다.
  sampleDataProvider 와 테스트는 그대로 둔다(테스트와 Supabase 없는 환경에서 쓴다).
- 시각은 UTC로 보내고 기기 시간으로 읽는다. 앱의 Factor 를 쓰는 파일은
  `import 'package:supabase_flutter/supabase_flutter.dart' hide Factor;` 로 가져온다.
- 요청이 실패하면 예외를 그대로 던진다(화면에 재시도 안내가 있다).
- 새 패키지를 추가하지 않는다.
</constraints>

<action_safety>
- Supabase 는 읽기만 한다.
- 검증이 모두 통과하면 지금 작업 브랜치에 커밋하고 push 한 뒤, main 대상 PR을 Open 상태로 만든다(초안 아님).
  PR 본문은 .github/pull_request_template.md 형식으로, 명세 ID와 flutter analyze / flutter test 결과를 적는다.
- main, frontend-integration 에 직접 push 하지 않는다. PR 병합과 승인은 하지 않는다(사람이 한다).
</action_safety>

<verification_loop>
- lib/features/settings/data/supabase_settings_repository.dart 와 그 테스트를 참고해,
  Supabase 를 가짜로 바꿔 끼우는 단위 테스트를 먼저 쓰고 실패하는 것을 확인한 뒤 구현한다.
- 끝나면 flutter analyze 와 flutter test 를 실행하고, 실패가 0이 될 때까지 고친다.
  새 error/warning 은 0 이어야 한다(기존 info 는 그대로 둬도 된다).
</verification_loop>

<output>
바꾼 파일 목록, 추가한 테스트 이름, flutter analyze / flutter test 마지막 줄 출력.
</output>
```

## 3단계: `TodosRepository` 구현

2단계 프롬프트에서 다음만 바꿔 새 대화로 보냅니다.

- `5.1, 5.2` → `5.1, 5.3`
- `lib/features/entries/data/`, `SupabaseEntriesRepository`, `entriesRepositoryProvider` → `lib/features/todos/data/`, `SupabaseTodosRepository`, `todosRepositoryProvider`
- `<constraints>`에 한 줄 추가: `- 할 일 알림(remind_at) 예약 코드는 바꾸지 않는다. 저장소만 바꾼다.`

## 4단계: `ai-comment` 함수와 `AiCommentService`

키는 먼저 사람이 넣습니다: Supabase 대시보드 → Edge Functions → Secrets → `OPENAI_API_KEY`.

```xml
<task>
docs/BACKEND_SPEC.md 6장 공통 규칙과 6.1 을 따라
supabase/functions/ai-comment/index.ts 를 만들고,
이 함수를 부르는 AiCommentService 구현을 만들어(명세 5.6) aiCommentServiceProvider 에 연결해 줘.
supabase/functions/delete-account/index.ts 의 구조(withSupabase, 오류 형식)를 그대로 따른다.
</task>

<constraints>
- AI는 OpenAI API 를 쓰고, 키는 Deno.env.get('OPENAI_API_KEY') 로만 읽는다. 키 값을 코드·로그·출력에 쓰지 않는다. 키 값을 물어보지도 않는다.
- 앱에서 OpenAI 를 직접 부르지 않는다. 앱은 이 함수만 부른다.
- 둘러보기와 테스트(supabaseClientProvider 가 null)는 지금의 FakeAiCommentService 를 그대로 쓴다.
  둘러보기는 로그인 상태가 아니라서 함수를 부르면 401이 난다.
- rate_limited 는 OpenAI 가 429 를 돌려줄 때만 쓴다. 호출 횟수를 세는 테이블은 만들지 않는다.
- AI 호출은 25초에서 끊고, 앱은 30초 안에 응답이 없으면 실패로 처리한다.
- 함수는 DB에 쓰지 않는다. 응답의 suggestions 는 0~10개, 각 1~100자로 자른다.
- 명세 표의 오류 코드(invalid_input, rate_limited, ai_failed, ai_timeout)를 그대로 쓴다.
- 함수를 배포하지 않는다. 파일만 만든다.
</constraints>

<action_safety>
- Supabase 는 읽기만 한다.
- 검증이 모두 통과하면 지금 작업 브랜치에 커밋하고 push 한 뒤, main 대상 PR을 Open 상태로 만든다(초안 아님).
  PR 본문은 .github/pull_request_template.md 형식으로, 명세 ID와 flutter analyze / flutter test 결과를 적는다.
- main, frontend-integration 에 직접 push 하지 않는다. PR 병합과 승인은 하지 않는다(사람이 한다).
</action_safety>

<verification_loop>
- 앱 쪽은 가짜 함수 호출로 성공·각 오류·시간 초과를 테스트한다.
- flutter analyze, flutter test 가 통과할 때까지 고친다.
</verification_loop>

<output>
바꾼 파일, 함수를 배포하고 확인하는 명령(사람이 실행할 것), 테스트 결과 마지막 줄.
</output>
```

## 5단계: 예전 테이블 정리 (팀 확인 뒤)

`people`, `diary`를 CSV로 내보내고(대시보드 Table Editor → Export) 팀이 지워도 된다고 한 뒤에 합니다.

```xml
<task>
docs/BACKEND_SPEC.md 7장 "지울 것"의 백엔드 팀원 SQL을 마이그레이션 파일로 만들어 줘.
먼저 MCP 로 지울 테이블·열을 참조하는 외래 키, 뷰, 함수, 정책이 있는지 확인해서 표로 보여 줘.
</task>
<action_safety>
- 운영 DB에 적용하지 않는다. 파일만 만든다.
- 파일을 만든 뒤 flutter analyze 와 flutter test 를 실행해 통과하는지 확인한다.
- 검증이 모두 통과하면 지금 작업 브랜치에 커밋하고 push 한 뒤, main 대상 PR을 Open 상태로 만든다(초안 아님).
  PR 본문은 .github/pull_request_template.md 형식으로, 명세 ID와 flutter analyze / flutter test 결과를 적는다.
- main, frontend-integration 에 직접 push 하지 않는다. PR 병합과 승인은 하지 않는다(사람이 한다).
</action_safety>
```

## PR 병합 전 확인 (사람)

- [ ] `flutter analyze`: 새 error/warning 0
- [ ] `flutter test`: 모두 통과
- [ ] 키·비밀 값이 diff에 없음 (`git diff main | grep -iE 'sk-|secret|service_role'` 결과 없음)
- [ ] 새로 가입한 계정에 샘플 기록이 보이지 않음
- [ ] 실제 앱에서 기록 저장 → 앱 껐다 켜기 → 남아 있음
- [ ] PR 본문은 `.github/pull_request_template.md` 형식, 명세 ID와 실행 결과 포함

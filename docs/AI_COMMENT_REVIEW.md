# AI 코멘트 함수와 앱 서비스 검토 (4단계)

기준: `BACKEND_SPEC.md` 5.6·6장 공통 규칙·6.1, 첨부 `CODEX_BACKEND_PROMPTS.md` 4단계.
관련 기능: F-05·F-08·F-12. 검증: T-18~T-21·T-26 (현행 일기 분석 구조에 맞춰 해석).
PR #77 병합 확인 후 최신 main에서 별도 브랜치로 구현했다.

## 구현과 동작

- `supabase/functions/ai-comment/index.ts`: 기존 delete-account와 같은 `withSupabase({ auth: 'user' })` 인증 구조. `@supabase/server`는 확인한 1.10.0으로 고정했다. verify_jwt는 기본 true를 사용한다.
- `handler.ts`: POST·JSON·사용자·감정 7종·강도 1~5·본문 1~2000자·요인 1~5개·말투를 확인한다. 입력에서 지정한 5개 필드만 OpenAI로 전달한다.
- OpenAI Responses API를 native fetch로 호출한다. 키는 `Deno.env.get('OPENAI_API_KEY')`로만 읽는다. 새 OpenAI SDK 의존성은 없다.
- 기본 모델 `gpt-6.1-terra`는 공식 문서에서 자연스러운 글쓰기·빠른 응답·Structured Outputs 지원을 확인한 초기 선택이다. 실제 한국어 코멘트 품질·지연·비용은 배포 전 팀이 확인해야 한다. `OPENAI_MODEL`로 변경 가능하나 Responses JSON schema와 `reasoning.effort: none` 호환 여부를 확인한다.
- `store: false`, JSON schema 출력, 최대 출력 1200토큰을 사용한다. 일기·키·업스트림 응답을 로깅하지 않는다. `store: false`가 제공업체의 모든 데이터 보관 정책을 없애는 것은 아니다.
- 코멘트는 비어 있으면 오류이며 문장 구분기로 최대 3문장만 반환한다. 제안은 빈 문자열을 제거하고 최대 10개·각 Unicode 코드포인트 100자로 잘라 반환한다.
- OpenAI 요청부터 응답 본문 읽기까지 25초 제한을 둔다. 초과하면 요청을 중단하고 504 `ai_timeout`을 반환한다.
- 400 `invalid_input`, OpenAI 429일 때만 429 `rate_limited`, 기타 AI 오류·거절·불완전/잘못된 응답은 502 `ai_failed`. 인증 오류는 401이다. 호출 횟수 테이블과 DB 쓰기는 없다.
- `SupabaseAiCommentService`는 함수에만 요청하며 30초 뒤 `ai_timeout`으로 실패한다. 상태 코드로 오류를 판별하므로 JSON이 아닌 플랫폼 401도 처리한다. 늦은 응답은 성공으로 바뀌지 않는다.
- `aiCommentServiceProvider`: 둘러보기가 아니고 Supabase client가 있을 때 함수 구현을 사용한다. 둘러보기·클라이언트 없는 테스트는 기존 FakeAiCommentService 그대로다.
- 기존 AnalysisService가 실패 시 일기를 보존하고 failed 표시·다시 분석을 처리한다. 함수는 결과만 돌려주며 앱 저장소가 저장한다.

## 검증 결과

- 앱 새 테스트 12개: `00:00 +12: All tests passed!`. 정상 입력·출력, 빈 제안, HTTP/SDK 400·401·429·502·504, 잘못된 응답, 30초 제한과 늦은 응답, 네트워크 오류, failed→재분석 done, Provider 선택 검증.
- 함수 테스트 6개: `ok | 6 passed | 0 failed (89ms)`. 인증·메서드·입력, OpenAI 요청 형태와 응답 정리, 429 구분, 키 없음·네트워크·파싱·거절·불완전 응답, Unicode 길이, timeout·AbortSignal·느린 응답 본문 검증. 네트워크/환경변수 권한 없이 가짜 fetch로 실행했다.
- `npx.cmd --yes deno check supabase/functions/ai-comment/index.ts`: exit 0, 실제 인증 래퍼 포함 타입 검사 통과.
- 전체 `flutter test --reporter expanded`: `00:41 +590: All tests passed!` (exit 0).
- `flutter analyze`: `11 issues found. (ran in 3.5s)` (exit 1). 기존 info 11건, error/warning과 새 진단 0건. 첨부 지침의 기존 info 허용 기준에 따라 기록한다.

## 사람이 설정·배포할 것

이번 작업에서는 키 존재 여부 조회, 배포, 실제 OpenAI 호출, 운영 DB 쓰기를 하지 않았다. 앱의 실제 AI 분석은 함수 배포 뒤 검증한다.

1. Supabase 프로젝트 `Re_Born` → Edge Functions → Secrets에서 `OPENAI_API_KEY`를 설정한다. 키를 채팅·소스·커밋에 넣지 않는다. 필요하면 `OPENAI_MODEL`도 설정한다.
2. PR 리뷰·승인 1명·병합 후 최신 main을 받아 아래 명령을 사람이 실행한다. 설치된 CLI의 `functions deploy --help`도 확인한다. 아래는 작업 시점 npx CLI에서 확인한 `--remote` 문법이다.

```powershell
npx.cmd --yes supabase functions deploy ai-comment --remote=cblolxoebahefwbyhoqe --use-api
npx.cmd --yes supabase functions list --remote=cblolxoebahefwbyhoqe
```

`--no-verify-jwt`를 붙이지 않는다. 목록과 대시보드에서 ai-comment가 배포되고 JWT 검증이 켜져 있는지 확인한다.

3. 정상 로그인된 앱에서 일기를 저장하고 코멘트·제안 수신을 확인한다. 함수 자체를 확인하려면 본인 사용자 access token을 안전하게 환경변수 `REBORN_USER_ACCESS_TOKEN`에 준비하고 다음 명령을 사람이 실행한다. 입력은 테스트 문장만 사용하고, 토큰 값을 출력하거나 공유하지 않는다. 성공 요청은 실제 AI 비용이 발생할 수 있다.

```powershell
$aiHeaders = @{
  Authorization = 'Bearer ' + $env:REBORN_USER_ACCESS_TOKEN
  apikey = $env:REBORN_SUPABASE_PUBLISHABLE_KEY
}
$aiBody = @{
  body = '친구와 산책해서 기분이 좋았다'
  emotion = 'joy'
  intensity = 3
  factors = @('친구')
  tone = 'warm'
} | ConvertTo-Json -Compress
Invoke-RestMethod -Uri 'https://cblolxoebahefwbyhoqe.supabase.co/functions/v1/ai-comment' -Method Post -Headers $aiHeaders -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($aiBody))
```

`REBORN_SUPABASE_PUBLISHABLE_KEY`는 앱용 publishable key이며 secret 키를 넣지 않는다. 토큰 없음/잘못된 토큰은 401, 잘못된 intensity는 400이어야 한다. OpenAI 실제 429를 만들려고 반복 호출하지 말고 오류 분기는 가짜 응답 테스트로 확인한다.

4. 앱 종료·재실행 후 코멘트 보존, 다시 분석, 둘러보기의 가짜 코멘트 동작을 확인한다. 배포 전에는 실사용 환경이 함수 미존재 오류로 failed가 될 수 있다.

## 재현 명령과 참고

```powershell
flutter test test/features/ai_comment/supabase_ai_comment_service_test.dart
npx.cmd --yes deno test supabase/functions/ai-comment/handler_test.ts
npx.cmd --yes deno check supabase/functions/ai-comment/index.ts
flutter analyze
flutter test
```

- [Supabase 함수 인증](https://supabase.com/docs/guides/functions/auth)
- [OpenAI Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs)
- [GPT-6.1 Terra 모델 문서](https://developers.openai.com/api/docs/models/gpt-6.1-terra)

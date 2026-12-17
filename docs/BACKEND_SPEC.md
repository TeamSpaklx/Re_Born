# 백엔드 명세

지금 `main`의 화면이 필요로 하는 백엔드를 정리한 문서입니다. 백엔드는 **Supabase만** 씁니다(Auth, PostgreSQL, Storage, Edge Functions). 따로 띄우는 서버는 없습니다.

- 기준: `main` 커밋 `280caf8`, `supabase_flutter` 2.17.2 (2026-12-15)
- 실제 DB는 **예전 구조라 지금 앱과 맞지 않습니다.** 7장을 먼저 보세요.

## 1. 지금 상태

| 기능 | 상태 |
|---|---|
| 가입·로그인·로그인 유지 | 동작 (Supabase Auth). 이메일 인증은 꺼 두어 가입하면 바로 로그인됩니다 |
| 닉네임·사진·설정 | 저장 안 됨 (앱 메모리) |
| 감정 기록 | `SupabaseEntriesRepository`로 `entries`·`ai_feedback` 저장·조회 (2단계) |
| 체크리스트 | `SupabaseTodosRepository`로 `todos` 저장·조회 (3단계) |
| AI 코멘트 | `SupabaseAiCommentService`·`ai-comment` 구현, 함수 배포·키 설정 필요 (4단계). 둘러보기·테스트는 가짜 문장 |
| 계정 삭제 | 안 됨 (화면만 있음) |

Supabase에 연결된 로그인 사용자는 DB에 저장한 기록·체크리스트를 읽으며 샘플을 넣지 않습니다. Supabase 없는 테스트는 기존 샘플 데이터(`lib/features/analysis/data/sample_data.dart`)를 사용합니다. 둘러보기는 빈 상태입니다.

## 2. 담당

| 담당 | 범위 |
|---|---|
| 윤재 (계정) | `profiles`, 사진 저장소, 가입·로그아웃·계정 삭제, `delete-account`, `SettingsRepository` 구현 |
| 백엔드 팀원 | `entries`, `ai_feedback`, `todos`, `ai-comment`, `EntriesRepository`·`TodosRepository`·`AiCommentService` 구현, 예전 테이블 정리 |

## 3. 화면별로 읽고 쓰는 것

| 화면 | 읽기 | 쓰기 |
|---|---|---|
| 회원가입 | 없음 | 계정, 닉네임 |
| 홈 | 닉네임, 기록, 체크리스트 | 행동 제안을 체크리스트에 담기·되돌리기 |
| 기록 작성·수정 | 직접 만든 요인 | 기록, 직접 만든 요인 |
| 기록 결과·상세 | 기록, AI 코멘트 | 제안을 체크리스트에 담기, 기록 삭제, 다시 분석 |
| 기록 탭 (달력·목록·체크리스트) | 기록, 체크리스트 | 기록 삭제, 체크리스트 추가·완료·수정·삭제, 할 일 시각 |
| 앱 시작 (스플래시) | 알림 설정, 체크리스트 | 없음 (기기 알림만 다시 예약) |
| 분석 (1주·1달·6개월·1년) | 기록 전체, 직접 만든 요인 | 없음 |
| 마이 | 닉네임, 이메일, 사진, 기록 수, 연속 기록 | 닉네임, 사진, 알림, AI 말투, 기록 전체 삭제, 로그아웃, 계정 삭제 |
| 알림 목록 | AI 코멘트가 있는 기록 | 없음 (읽음 표시는 기기 메모리) |

그래프, 연속 기록, 감정 통계, 점수, 키워드, 위기 표현 점검은 **앱이 계산합니다.** 서버에 따로 만들지 않습니다.

기기에만 두는 것: 화면 모드, 앱 잠금, 인트로를 봤는지, OS 알림 예약.

## 4. 데이터 구조

- 모든 테이블에 RLS를 켜고 `authenticated`에게만 `select`, `insert`, `update`, `delete` 권한을 줍니다. `anon`에게는 주지 않습니다.
- 네 동작 모두 `(select auth.uid()) = user_id`인 행만 허용합니다(`update`는 `using`과 `with check` 둘 다).
- `user_id`의 기본값은 `auth.uid()`이고 `auth.users(id) on delete cascade`를 겁니다.
- 형식에 `null`이라고 적지 않은 열은 `not null`입니다.

### 4.1 `profiles` (윤재)

| 열 | 형식 | 규칙 |
|---|---|---|
| `user_id` | uuid PK | |
| `nickname` | text | 12자 이하. 빈 값은 아직 안 정한 상태. 앱은 1~12자를 받음 |
| `profile_image` | text, null | 사진 저장소 안의 경로 |
| `comment_tone` | text | `warm`(기본), `plain` |
| `notification_ai_comment` | bool | 기본 true |
| `notification_reminder` | bool | 기본 false |
| `notification_reminder_time` | varchar(5) | `HH:mm`, 기본 `21:00` |
| `notification_todo_reminder` | bool | 기본 true |
| `custom_factors` | jsonb | `[{"label": "...", "emoji": "..."}]`, 기본 `[]` |
| `created_at` | timestamptz | 기본 `now()` |

- 가입할 때 닉네임을 `signUp`의 `data`로 넘기고 DB 트리거가 `profiles` 행을 만듭니다(5.5). `AuthRepository.signUp`에 닉네임 인자를 더해야 합니다.
- 이미 가입한 계정에는 행이 없을 수 있습니다. 한 번 채워 넣고, 앱도 행이 없으면 기본값으로 처리합니다.
- 정책은 위 공통 규칙대로 동작별 4개(`profiles_owner_select`·`insert`·`update`·`delete`, 대상 `authenticated`)입니다. 예전 `profiles_owner_all`(대상 public, `auth.uid()`를 행마다 계산)은 `20261217113914_tighten_profiles_rls.sql`이 바꿉니다. 접근 범위는 같고(본인 행만), 앱의 upsert도 그대로 됩니다. 확인: 임시 PGlite 0.3.14로 `node supabase/tests/check_profiles_rls.cjs <pglite 경로>`(운영 DB에 접속하지 않음).

### 4.2 사진 저장소 `avatars` (윤재)

비공개 버킷, 5MB 이하 이미지(jpeg·png·webp·heic), 경로는 `{user_id}/파일명`입니다. 본인 폴더만 읽기·추가·수정·삭제할 수 있습니다.

### 4.3 `entries` (백엔드 팀원)

| 열 | 형식 | 규칙 |
|---|---|---|
| `id` | uuid PK | DB가 생성 |
| `user_id` | uuid | |
| `body` | text | 앞뒤 공백 제외 1~2000자 |
| `emotion` | text | `joy`, `sadness`, `neutral`, `anger`, `anxiety`, `love`, `excited` |
| `intensity` | smallint | 1~5 |
| `score` | smallint | −5~+5 |
| `factors` | text[] | 기본 `{}`. 앱은 1~5개를 요구, DB는 5개까지 |
| `created_at` | timestamptz | **사용자가 고른 시각.** 미래는 거절(시계 오차 5분 허용) |
| `analysis_status` | text | `pending`(기본), `done`, `failed` |
| `analysis_keywords` | text[], null | |
| `analyzed_at` | timestamptz, null | |

인덱스: `(user_id, created_at desc)`

### 4.4 `ai_feedback` (백엔드 팀원)

| 열 | 형식 | 규칙 |
|---|---|---|
| `entry_id` | uuid PK | `entries(id) on delete cascade` |
| `user_id` | uuid | 추가·수정할 때 그 기록이 본인 것인지도 검사 |
| `comment` | text | 1~3문장 |
| `suggestions` | text[] | 0~10개, 각 1~100자(체크리스트 제목이 되기 때문) |
| `created_at` | timestamptz | 기본 `now()` |

### 4.5 `todos` (백엔드 팀원)

| 열 | 형식 | 규칙 |
|---|---|---|
| `id` | uuid PK | DB가 생성 |
| `user_id` | uuid | |
| `title` | text | 앞뒤 공백 제외 1~100자 |
| `done` | bool | 기본 false |
| `done_at` | timestamptz, null | |
| `source` | text | `manual`(기본), `suggestion` |
| `entry_id` | uuid, null | `entries(id) on delete set null` |
| `remind_at` | timestamptz, null | |
| `created_at` | timestamptz | 앱이 보낸 시각 |

## 5. 앱에서 Supabase를 부르는 방법

화면은 저장소 인터페이스만 보므로, 아래 내용을 `Supabase…Repository`에 넣고 `lib/app/data_providers.dart`의 provider를 바꾸면 됩니다. 요청이 실패하면 예외를 그대로 던집니다(화면에 재시도 안내가 있습니다).

기록·체크리스트는 provider에서 `CachedEntriesRepository`·`CachedTodosRepository`로 한 번 감쌉니다. 목록은 처음 한 번만 받고, 이 앱에서 쓴 변경은 받아 둔 목록에 바로 반영해 화면이 다시 불러도 서버 요청이 생기지 않습니다(설정 저장소와 같은 방식). 그래서 다른 기기에서 바꾼 내용은 앱을 다시 켜거나 다시 로그인해야 보입니다(로그인·로그아웃마다 저장소를 새로 만들어, 같은 계정으로 다시 로그인해도 서버에서 다시 받습니다). 쓰기에 실패하면 받아 둔 목록을 버리고 다음에 다시 받습니다. 새 기록은 규칙 분석 결과(`analysis_keywords`, `analyzed_at`)를 같은 insert에 담아 한 번에 저장합니다.

### 5.1 공통

```dart
String? utc(DateTime? t) => t?.toUtc().toIso8601String();
DateTime local(String s) => DateTime.parse(s).toLocal();
```

- 시각은 **UTC로 보내고 기기 시간으로 읽습니다.** 안 그러면 날짜가 밀립니다.
- enum은 이름 그대로 저장합니다(`emotion.name`, `status.name`, `source.name`, `tone.name`).
- Supabase SDK에도 `Factor`라는 이름이 있습니다. 앱의 `Factor`를 쓰는 파일은 `import 'package:supabase_flutter/supabase_flutter.dart' hide Factor;`로 가져옵니다.

### 5.2 `EntriesRepository`

```dart
Entry entryFromRow(Map<String, dynamic> r) {
  // entry_id가 PK라 ai_feedback은 객체 하나(없으면 null)로 옵니다.
  final f = r['ai_feedback'] as Map<String, dynamic>?;
  final analyzedAt = r['analyzed_at'] as String?;
  return Entry(
    id: r['id'] as String,
    body: r['body'] as String,
    emotion: Emotion.values.byName(r['emotion'] as String),
    intensity: r['intensity'] as int,
    score: r['score'] as int,
    createdAt: local(r['created_at'] as String),
    factors: List<String>.from(r['factors'] as List),
    analysisStatus: AnalysisStatus.values.byName(
      r['analysis_status'] as String,
    ),
    analysis: analyzedAt == null
        ? null
        : EntryAnalysis(
            keywords: List<String>.from(r['analysis_keywords'] as List? ?? []),
            analyzedAt: local(analyzedAt),
            feedback: f == null
                ? null
                : AiFeedback(
                    comment: f['comment'] as String,
                    suggestions: List<String>.from(f['suggestions'] as List),
                    createdAt: local(f['created_at'] as String),
                  ),
          ),
  );
}

Future<List<Entry>> listEntries(SupabaseClient db) async {
  const size = 1000; // 한 번에 받는 최대 행 수
  final all = <Entry>[];
  for (var from = 0; ; from += size) {
    final rows = await db
        .from('entries')
        .select('*, ai_feedback(*)')
        .order('created_at', ascending: false)
        .order('id')
        .range(from, from + size - 1);
    all.addAll(rows.map(entryFromRow));
    if (rows.length < size) return all;
  }
}

Future<Entry?> getEntry(SupabaseClient db, String id) async {
  final row = await db
      .from('entries')
      .select('*, ai_feedback(*)')
      .eq('id', id)
      .maybeSingle();
  return row == null ? null : entryFromRow(row);
}

Future<Entry> createEntry(
  SupabaseClient db, {
  required String body,
  required Emotion emotion,
  required int intensity,
  required int score,
  required DateTime createdAt,
  List<String> factors = const [],
}) async {
  final row = await db
      .from('entries')
      .insert({
        'body': body,
        'emotion': emotion.name,
        'intensity': intensity,
        'score': score,
        'created_at': utc(createdAt),
        'factors': factors,
      })
      .select()
      .single();
  return entryFromRow(row);
}

Future<void> updateEntry(SupabaseClient db, Entry e) async {
  final feedback = e.feedback;
  if (feedback != null) {
    await db.from('ai_feedback').upsert({
      'entry_id': e.id,
      'comment': feedback.comment,
      'suggestions': feedback.suggestions,
      'created_at': utc(feedback.createdAt),
    }, onConflict: 'entry_id');
  }
  await db
      .from('entries')
      .update({
        'body': e.body,
        'emotion': e.emotion.name,
        'intensity': e.intensity,
        'score': e.score,
        'created_at': utc(e.createdAt),
        'factors': e.factors,
        'analysis_status': e.analysisStatus.name,
        'analysis_keywords': e.analysis?.keywords,
        'analyzed_at': utc(e.analysis?.analyzedAt),
      })
      .eq('id', e.id);
  if (feedback == null) {
    await db.from('ai_feedback').delete().eq('entry_id', e.id);
  }
}

Future<void> deleteEntry(SupabaseClient db, String id) async {
  await db.from('entries').delete().eq('id', id);
}

Future<void> deleteAllEntries(SupabaseClient db) async {
  await db.from('entries').delete().eq('user_id', db.auth.currentUser!.id);
}
```

- `update`는 `ai_feedback`을 받은 값에 맞춥니다. 요인 이름만 바꿀 때도 `update`를 쓰므로 코멘트를 무조건 지우면 안 됩니다.
- 두 번에 나눠 쓰므로 중간에 끊기면 상태와 코멘트가 어긋날 수 있습니다. 코멘트가 먼저 저장되므로 "다시 분석"으로 복구됩니다.
- `getEntry`의 id가 uuid 형식이 아니면(예전 알림 등) 오류가 납니다. 이때는 null로 바꿉니다.

### 5.3 `TodosRepository`

```dart
Todo todoFromRow(Map<String, dynamic> r) {
  final doneAt = r['done_at'] as String?;
  final remindAt = r['remind_at'] as String?;
  return Todo(
    id: r['id'] as String,
    title: r['title'] as String,
    createdAt: local(r['created_at'] as String),
    done: r['done'] as bool,
    doneAt: doneAt == null ? null : local(doneAt),
    source: TodoSource.values.byName(r['source'] as String),
    entryId: r['entry_id'] as String?,
    remindAt: remindAt == null ? null : local(remindAt),
  );
}

Future<List<Todo>> listTodos(SupabaseClient db) async {
  final rows = await db
      .from('todos')
      .select()
      .order('created_at', ascending: false);
  return rows.map(todoFromRow).toList();
}

Future<Todo> createTodo(
  SupabaseClient db, {
  required String title,
  required DateTime createdAt,
  TodoSource source = TodoSource.manual,
  String? entryId,
  DateTime? remindAt,
}) async {
  final row = await db
      .from('todos')
      .insert({
        'title': title,
        'created_at': utc(createdAt),
        'source': source.name,
        'entry_id': entryId,
        'remind_at': utc(remindAt),
      })
      .select()
      .single();
  return todoFromRow(row);
}

Future<void> updateTodo(SupabaseClient db, Todo t) async {
  await db
      .from('todos')
      .update({
        'title': t.title,
        'done': t.done,
        'done_at': utc(t.doneAt), // null도 그대로 보내야 지워집니다
        'remind_at': utc(t.remindAt),
      })
      .eq('id', t.id);
}

Future<void> deleteTodo(SupabaseClient db, String id) async {
  await db.from('todos').delete().eq('id', id);
}

Future<void> deleteAllTodos(SupabaseClient db) async {
  await db.from('todos').delete().eq('user_id', db.auth.currentUser!.id);
}
```

할 일이 1,000개를 넘을 수 있게 되면 `listEntries`처럼 나눠 읽습니다.

### 5.4 `SettingsRepository`와 사진

```dart
Future<AppSettings> getSettings(
  SupabaseClient db,
  Future<String> Function(String key) downloadPhoto,
) async {
  final uid = db.auth.currentUser?.id;
  if (uid == null) return const AppSettings(nickname: '');
  final r = await db.from('profiles').select().eq('user_id', uid).maybeSingle();
  if (r == null) return const AppSettings(nickname: '');
  final key = r['profile_image'] as String?;
  return AppSettings(
    nickname: r['nickname'] as String,
    profileImagePath: key == null ? null : await downloadPhoto(key),
    commentTone: CommentTone.values.byName(r['comment_tone'] as String),
    notifications: NotificationPrefs(
      aiComment: r['notification_ai_comment'] as bool,
      reminder: r['notification_reminder'] as bool,
      reminderTime: r['notification_reminder_time'] as String,
      todoReminder: r['notification_todo_reminder'] as bool,
    ),
    customFactors: [
      for (final m in r['custom_factors'] as List)
        Factor.custom(
          (m as Map)['label'] as String,
          emoji: m['emoji'] as String,
        ),
    ],
  );
}

Future<void> saveSettings(
  SupabaseClient db,
  AppSettings s,
  String? photoKey,
) async {
  await db.from('profiles').upsert({
    'user_id': db.auth.currentUser!.id,
    'nickname': s.nickname,
    'profile_image': photoKey,
    'comment_tone': s.commentTone.name,
    'notification_ai_comment': s.notifications.aiComment,
    'notification_reminder': s.notifications.reminder,
    'notification_reminder_time': s.notifications.reminderTime,
    'notification_todo_reminder': s.notifications.todoReminder,
    'custom_factors': [
      for (final f in s.customFactors) {'label': f.label, 'emoji': f.emoji},
    ],
  }, onConflict: 'user_id');
}

Future<String> uploadPhoto(SupabaseClient db, String localPath) async {
  final ext = localPath.split('.').last.toLowerCase();
  final key =
      '${db.auth.currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}.$ext';
  await db.storage.from('avatars').upload(key, File(localPath));
  return key;
}

Future<String> downloadPhoto(SupabaseClient db, String key) async {
  final file = File(
    '${Directory.systemTemp.path}/avatar_${key.split('/').last}',
  );
  if (!await file.exists()) {
    await file.writeAsBytes(await db.storage.from('avatars').download(key));
  }
  return file.path;
}

Future<void> removePhoto(SupabaseClient db, String key) async {
  await db.storage.from('avatars').remove([key]);
}
```

- 앱 화면은 기기 파일 경로만 다루므로, 위처럼 하면 화면을 고치지 않아도 됩니다.
- `save()`는 설정 전체를 받습니다. `profileImagePath`가 null이면 기존 사진을 지우고, 지금 받아 둔 경로와 다르면 새로 올린 뒤 이전 사진을 지우고, 같으면 저장 경로를 그대로 둡니다.
- 로그인하지 않았을 때도 `get()`을 부릅니다(앱 시작). 기본값을 돌려줍니다.
- 둘러보기는 지금처럼 빈 메모리 저장소를 씁니다.

### 5.5 `AuthRepository`

```dart
Future<void> signUpWithNickname(
  SupabaseClient db,
  String email,
  String password,
  String nickname,
) async {
  await db.auth.signUp(
    email: email.trim().toLowerCase(),
    password: password,
    data: {'nickname': nickname.trim()},
  );
}

Future<void> deleteAccountRemote(SupabaseClient db, String password) async {
  try {
    await db.functions.invoke('delete-account', body: {'password': password});
  } on FunctionException catch (e) {
    throw AuthFailure(
      e.status == 403
          ? AuthFailureType.invalidCredentials
          : AuthFailureType.unknown,
    );
  }
  await db.auth.signOut(); // 기기에 남은 로그인 정보를 지웁니다
}
```

로그인·로그아웃은 이미 구현돼 있습니다(`SupabaseAuthRepository`). 네트워크 오류는 기존 코드처럼 `AuthFailureType.network`로 바꿉니다.

### 5.6 `AiCommentService`

```dart
Future<AiFeedback> requestComment(
  SupabaseClient db,
  Entry e,
  CommentTone tone,
  DateTime now,
) async {
  final res = await db.functions.invoke(
    'ai-comment',
    body: {
      'body': e.body,
      'emotion': e.emotion.name,
      'intensity': e.intensity,
      'factors': e.factors,
      'tone': tone.name,
    },
  );
  final data = res.data as Map<String, dynamic>;
  return AiFeedback(
    comment: data['comment'] as String,
    suggestions: List<String>.from(data['suggestions'] as List),
    createdAt: now,
  );
}
```

## 6. 함수 (Edge Functions)

- 둘 다 `POST`, JSON, 로그인한 사용자만 부릅니다. `verify_jwt`는 켜 두고(기본값), `@supabase/server`의 `withSupabase({ auth: 'user' })`로 사용자를 확인합니다.
- AI 키와 secret 키는 함수의 비밀 값에만 둡니다.
- 함수가 돌려주는 오류는 `{ "error": { "code": "..." } }`입니다. 토큰이 없거나 잘못되면 플랫폼이 401을 돌려줍니다(본문 형식이 다를 수 있으므로 상태 코드로 판단합니다).

### 6.1 `ai-comment` (백엔드 팀원)

요청

```json
{
  "body": "친구랑 다퉈서 속상했다",
  "emotion": "sadness",
  "intensity": 4,
  "factors": ["친구"],
  "tone": "warm"
}
```

응답 `200`

```json
{
  "comment": "많이 속상했겠어요.",
  "suggestions": ["잠깐 산책하기"]
}
```

| 상태 | code | 뜻 |
|---|---|---|
| 400 | `invalid_input` | 4장의 규칙에 안 맞는 값 |
| 429 | `rate_limited` | 호출이 너무 잦음 |
| 502 | `ai_failed` | AI 호출 실패 또는 응답 형식 오류 |
| 504 | `ai_timeout` | AI가 제때 답하지 않음 |

- 앱은 **30초** 안에 응답이 없으면 실패로 처리합니다. 함수는 AI 호출을 25초에서 끊습니다.
- 앱은 어떤 오류든 `failed`로 표시하고 "다시 분석"을 보여 줍니다.
- `comment`는 빈 값이면 안 됩니다. `suggestions`는 0~10개, 각 1~100자로 잘라서 돌려줍니다.
- 함수는 DB에 쓰지 않습니다. 결과는 앱이 `updateEntry`로 저장합니다.
- 강한 부정 감정에도 차분한 문장을 씁니다. 위기 표현 안내는 앱이 따로 합니다.

### 6.2 `delete-account` (윤재)

요청 `{ "password": "..." }`, 응답 `200` `{ "deleted": true }`

| 상태 | code | 뜻 |
|---|---|---|
| 400 | `invalid_input` | 비밀번호가 없음 |
| 403 | `invalid_password` | 비밀번호가 틀림 |
| 500 | `delete_failed` | 삭제 실패. 다시 시도할 수 있어야 함 |

함수가 하는 순서
1. 로그인한 사용자의 이메일과 받은 비밀번호로 본인인지 확인합니다.
2. `avatars/{user_id}/`의 파일을 모두 지웁니다(파일이 남아 있으면 계정 삭제가 거절됩니다).
3. Auth 계정을 삭제합니다. 테이블 행은 `cascade`로 함께 지워집니다.

앱은 성공한 뒤에만 "삭제 완료"를 보여 줍니다.

## 7. 실제 DB와 바꿀 것

2026-12-15에 운영 DB(`Re_Born`)를 읽어 확인했습니다. 예전 마이그레이션(커밋 `7c72201`)이 그대로 적용돼 있어 **지금 상태로 연결하면 저장이 실패합니다.**

| 항목 | 지금 DB | 지금 앱 | 결과 |
|---|---|---|---|
| 감정 강도 | 1~3 | 1~5 | 4·5 저장 실패 |
| 점수 | −3~+3 | −5~+5 | 강한 감정 저장 실패 |
| 감정 종류 | `joy`, `gratitude`, `excitement`, `calm`, `hurt`, `anxiety`, `anger`, `sadness` | 4.3의 7종 | 무표정·사랑·신남 저장 실패 |
| 영향 요인 | 열 없음 | `factors` | 저장 실패 |
| AI 코멘트 | 테이블 없음 | `ai_feedback` | 저장 불가 |
| 체크리스트 | `entry_id`, `remind_at` 없음 | 4.5 | 저장 실패 |
| 프로필 | 사진·말투·AI 알림·할 일 알림·요인 열 없음 | 4.1 | 저장 불가 |
| 사진 저장소 | 버킷 없음 | `avatars` | 저장 불가 |
| 가입 시 프로필 생성 | 트리거 없음 | 4.1 | 닉네임이 남지 않음 |
| Edge Functions | 없음 | 6장의 2개 | AI 코멘트·계정 삭제 불가 |

`entries`, `todos`는 0행이라 제약을 고쳐도 잃는 데이터가 없습니다.

### 지울 것

지금 앱과 관련 없는 테이블과 열은 남기지 않습니다.

5단계 정리 마이그레이션 파일은 작성했으며 운영 DB에는 아직 적용하지 않았습니다. 사용자의 백업·팀 확인과 읽기 전용 의존성 점검 결과, 적용 전후 확인 방법은 [LEGACY_SCHEMA_CLEANUP_REVIEW.md](./LEGACY_SCHEMA_CLEANUP_REVIEW.md)에 정리합니다. 아래 SQL의 프로필 열 정리는 계정 담당 범위이므로 이번 파일에 포함하지 않습니다.

> ⚠️ `people`에 2행, `diary`에 10행이 있습니다(2026-10-23에 만든 것). **지우면 되돌릴 수 없으므로** 실행 직전에 필요하면 내보냅니다. 예전 서버(커밋 `7c72201`)가 아직 돌고 있으면 먼저 내립니다.

백엔드 팀원

```sql
alter table public.entries drop column if exists person_id;
alter table public.todos
  drop column if exists person_id,
  drop column if exists insight_id;
drop table if exists
  public.index_history, public.insights, public.people, public.diary;
```

윤재

```sql
alter table public.profiles
  drop column if exists consent_privacy,
  drop column if exists consent_ai_analysis,
  drop column if exists consent_analytics,
  drop column if exists notification_insight;
```

## 8. 앱에서 같이 고쳐야 하는 것

| 항목 | 내용 | 담당 |
|---|---|---|
| 계정을 바꾸면 이전 데이터가 남을 수 있음 | 로그인·로그아웃 때 목록을 다시 읽지 않습니다. 저장소 provider가 로그인 사용자를 보도록 바꿉니다 | 윤재 |
| 가입 직후 저장 순서 | 앱은 `sessionProvider`를 바꾸기 **전에** 닉네임을 저장합니다. 저장소는 Supabase의 현재 사용자를 직접 읽어야 합니다 | 윤재 |
| 로그아웃 후 남는 알림 | 로그아웃해도 할 일 알림(제목 포함)과 기록 리마인드가 취소되지 않습니다. 둘 다 취소합니다 | 윤재 |
| 로그인 후 알림 | 알림 예약은 앱 시작 때만 맞춥니다. 로그인 직후에도 맞춥니다 | 윤재 |
| 계정 삭제 순서 | 지금은 계정을 지운 뒤 할 일 알림을 취소해서, 서버를 연결하면 목록이 비어 알림이 남습니다. **먼저 취소**하고, 삭제 후의 `deleteAll` 호출은 없앱니다 | 윤재 |
| 요인 이름 바꾸기 | 그 요인을 쓴 기록도 함께 바뀝니다. 프로필 저장과 기록 저장이 둘 다 필요합니다 | 모두 |
| 샘플 데이터 | 저장을 연결한 기능부터 로그인 사용자에게서 뺍니다. 테스트에서는 계속 씁니다 | 모두 |
| 로그아웃 | 네트워크가 끊기면 실패 처리가 없습니다 | 윤재 |
| 계정 삭제 화면 | 없어진 "인물과 관계 지수" 문구가 남아 있습니다 | 윤재 |

## 9. 확인할 것

- [ ] 앱을 껐다 켜도 닉네임·사진·설정·기록·체크리스트가 남는다
- [ ] 계정 A의 데이터가 계정 B에 보이지 않는다 (로그아웃 후 바로 다른 계정 로그인 포함)
- [ ] 감정 7종과 강도 1~5가 모두 저장된다
- [ ] 지난 날짜 기록은 그 날짜에 보이고, 미래 시각은 거절된다
- [ ] 기록을 고치면 이전 AI 코멘트가 사라지고 새로 받는다
- [ ] 요인 이름을 바꿔도 AI 코멘트가 남는다
- [ ] 기록 전체 삭제 후 프로필은 남는다
- [ ] 계정 삭제 후 그 사용자의 행과 사진이 남지 않는다
- [ ] 로그아웃한 계정의 알림이 오지 않는다
- [ ] 네트워크가 끊겨도 앱이 꺼지지 않고 안내가 나온다

## 10. 정한 것과 정할 것

정한 것 (2026-12-15)
- 백엔드는 Supabase만 씁니다.
- 시연용으로 이메일 인증을 껐습니다. 시연 뒤에 다시 켤지 봅니다.
- 앱과 관련 없는 예전 테이블·열은 지웁니다.
- `custom_factors`는 이름과 이모지를 함께 저장하므로 `jsonb`입니다.

AI 구현 (4단계)
- 첨부 작업 지침에 따라 OpenAI Responses API를 사용합니다. `OPENAI_API_KEY`는 함수 Secrets에 사람이 설정합니다.
- 기본 모델은 `gpt-6.1-terra`이며 `OPENAI_MODEL` 서버 환경변수로 변경할 수 있습니다. 키·비용 관리 담당은 팀에서 정합니다. 상세 배포·검증 절차는 [AI_COMMENT_REVIEW.md](./AI_COMMENT_REVIEW.md)를 봅니다.

## 11. 남은 일 (인수인계)

| 순서 | 일 | 담당 | 상태 |
|---|---|---|---|
| 1 | 명세 확인 | 모두 | 대기 |
| 2 | 실제 DB 확인 | 윤재 | 완료 (2026-12-15) |
| 3 | `profiles`, `avatars`, 트리거 | 윤재 | 완료 (2026-12-15) |
| 4 | `SettingsRepository` 연결, 계정 화면 수정 | 윤재 | 완료 (2026-12-15) |
| 5 | `delete-account` | 윤재 | 완료 (2026-12-15) |
| 6 | `entries`, `ai_feedback`, `todos`, 예전 테이블 정리, 저장소 구현 | 팀원 | 대기 |
| 7 | `ai-comment` | 팀원 | 대기 |
| 8 | 9장 전체 확인 | 모두 | 대기 |

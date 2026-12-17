import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../core/errors/app_error_log.dart';
import '../core/platform/device_auth_service.dart';
import '../core/platform/image_picker_service.dart';
import '../core/platform/notification_service.dart';
import '../core/providers/clock_provider.dart';
import '../features/ai_comment/data/ai_comment_service.dart';
import '../features/ai_comment/data/fake_ai_comment_service.dart';
import '../features/ai_comment/data/supabase_ai_comment_service.dart';
import '../features/analysis/analysis_service.dart';
import '../features/analysis/data/sample_data.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/in_memory_auth_repository.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/entries/data/cached_entries_repository.dart';
import '../features/entries/data/demo_seed_entries_repository.dart';
import '../features/entries/data/entries_repository.dart';
import '../features/entries/data/in_memory_entries_repository.dart';
import '../features/entries/data/supabase_entries_repository.dart';
import '../features/settings/data/in_memory_settings_repository.dart';
import '../features/settings/data/settings_repository.dart';
import '../features/settings/data/supabase_settings_repository.dart';
import '../features/settings/models/app_settings.dart';
import '../features/todos/data/cached_todos_repository.dart';
import '../features/todos/data/demo_seed_todos_repository.dart';
import '../features/todos/data/in_memory_todos_repository.dart';
import '../features/todos/data/supabase_todos_repository.dart';
import '../features/todos/data/todos_repository.dart';
import 'guest_mode.dart';

/// **저장소 교체 지점.** 백엔드가 Supabase 구현을 만들면 아래 저장소 provider와 [aiCommentServiceProvider]의
/// 한 줄씩만 바꾼다(예: `InMemoryEntriesRepository(...)` → `SupabaseEntriesRepository(...)`). 화면과 분석 코드는 그대로다.
/// 기록·체크리스트는 Supabase가 있으면 서버를 쓰고, 둘러보기·클라이언트 없는 테스트는 메모리를 쓴다.
final sampleDataProvider = Provider<SampleData>(
  (ref) => buildSampleData(ref.watch(clockProvider)()),
);

/// 시연용 샘플 데이터를 실제 저장소 위에 합쳐 보일지. 시연 빌드에서만 켠다:
/// `flutter run --dart-define=DEMO_SEED=true`. 샘플은 앱 메모리에만 있고 서버에 쓰지 않는다.
final demoSeedProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('DEMO_SEED'),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => InMemoryAuthRepository(),
);

/// "둘러보기"([guestModeProvider])면 기록·체크리스트가 빈 저장소로, 설정은 기본값으로 바뀐다.
/// 다른 계정으로 로그인하면([dataOwnerProvider]) 저장소를 새로 만든다. Supabase 저장소로 바꿔도 이 줄은 남긴다.
final entriesRepositoryProvider = Provider<EntriesRepository>((ref) {
  ref.watch(dataOwnerProvider);
  final guest = ref.watch(guestModeProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!guest && client != null) {
    // 목록을 한 번만 받고 바뀐 것만 반영해, 화면이 다시 불러도 서버 요청이 생기지 않게 한다.
    // 로그인·로그아웃마다 새로 만들어, 같은 계정으로 다시 로그인하면 서버에서 다시 받는다.
    ref.watch(sessionProvider);
    final real = CachedEntriesRepository(
      SupabaseEntriesRepository(SupabaseEntriesClientGateway(client)),
    );
    if (!ref.watch(demoSeedProvider)) return real;
    return DemoSeedEntriesRepository(
      real: real,
      seed: ref.watch(sampleDataProvider).entries,
    );
  }
  return InMemoryEntriesRepository(
    initial: guest ? const [] : ref.watch(sampleDataProvider).entries,
  );
});

final todosRepositoryProvider = Provider<TodosRepository>((ref) {
  ref.watch(dataOwnerProvider);
  final guest = ref.watch(guestModeProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!guest && client != null) {
    ref.watch(sessionProvider);
    final real = CachedTodosRepository(
      SupabaseTodosRepository(SupabaseTodosClientGateway(client)),
    );
    if (!ref.watch(demoSeedProvider)) return real;
    final sample = ref.watch(sampleDataProvider);
    return DemoSeedTodosRepository(
      real: real,
      seed: sample.todos,
      seedEntryIds: {for (final e in sample.entries) e.id},
    );
  }
  return InMemoryTodosRepository(
    initial: guest ? const [] : ref.watch(sampleDataProvider).todos,
  );
});

/// Supabase가 준비됐을 때만 값이 있다(`main.dart`). 테스트에서는 null이라 메모리 저장소를 쓴다.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) => null);

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final guest = ref.watch(guestModeProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!guest && client != null) {
    // 계정이 바뀌면 새 저장소가 되어, 설정을 다시 읽는다.
    ref.watch(sessionProvider);
    return SupabaseSettingsRepository(SupabaseSettingsClientGateway(client));
  }
  return InMemorySettingsRepository(
    guest
        ? const AppSettings(nickname: '')
        : ref.watch(sampleDataProvider).settings,
  );
});

/// 일기 AI 코멘트. 로그인 환경은 Edge Function, 둘러보기·테스트는 가짜 구현을 쓴다.
/// 외부 AI API 키는 서버에만 둔다(앱 코드·커밋에 넣지 않는다).
final aiCommentServiceProvider = Provider<AiCommentService>((ref) {
  final clock = ref.watch(clockProvider);
  final guest = ref.watch(guestModeProvider);
  final client = ref.watch(supabaseClientProvider);
  if (!guest && client != null) {
    return SupabaseAiCommentService(
      SupabaseAiCommentFunctionGateway(client),
      clock: clock,
    );
  }
  return FakeAiCommentService(clock: clock);
});

/// 일기 저장 → 규칙 분석 → AI 코멘트 체인. 저장소·AI 구현만 바뀌면 그대로 쓴다.
final analysisServiceProvider = Provider<AnalysisService>(
  (ref) => AnalysisService(
    entries: ref.watch(entriesRepositoryProvider),
    aiComment: ref.watch(aiCommentServiceProvider),
    clock: ref.watch(clockProvider),
    onError: (error, stack) =>
        ref.read(appErrorLogProvider).record(error, stack, where: 'analysis'),
  ),
);

/// 프로필 사진을 가져오는 서비스(갤러리·카메라). 테스트에서 가짜로 바꾼다.
final imagePickerServiceProvider = Provider<ImagePickerService>(
  (ref) => DeviceImagePickerService(),
);

/// OS 알림 권한과 기록 리마인드 예약. 테스트에서 가짜로 바꾼다.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = LocalNotificationService();
  ref.onDispose(service.dispose);
  return service;
});

/// 앱 잠금에 쓰는 기기 인증(Face ID·지문·기기 암호). 테스트에서 가짜로 바꾼다.
final deviceAuthServiceProvider = Provider<DeviceAuthService>(
  (ref) => LocalAuthDeviceAuthService(),
);

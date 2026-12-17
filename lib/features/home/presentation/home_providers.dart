import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/data_revision.dart';
import '../../../core/providers/clock_provider.dart';
import '../../analysis/home_summary_builder.dart';
import '../models/home_summary.dart';

/// 홈 화면 데이터. 저장소들에서 읽어 앱이 조립한다(`buildHomeSummary`).
/// 기록·체크리스트 등이 바뀌면([dataRevisionProvider]) 다시 만든다.
/// 실패하면 자동 재시도 없이 오류 화면의 "다시 시도"로 다시 부른다.
final homeSummaryProvider = FutureProvider<HomeSummary>((ref) async {
  ref.watch(dataRevisionProvider);
  final now = ref.watch(clockProvider)();
  // 셋은 서로 기다릴 필요가 없어 동시에 받는다(차례로 받으면 시간이 더해진다).
  final (settings, entries, todos) = await (
    ref.watch(settingsRepositoryProvider).get(),
    ref.watch(entriesRepositoryProvider).list(),
    ref.watch(todosRepositoryProvider).list(),
  ).wait;
  return buildHomeSummary(
    nickname: settings.nickname,
    now: now,
    entries: entries,
    todos: todos,
  );
}, retry: (retryCount, error) => null);

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/guest_mode.dart';
import 'package:reborn_app/features/auth/models/auth_user.dart';
import 'package:reborn_app/features/auth/presentation/auth_providers.dart';
import 'package:reborn_app/features/entries/data/cached_entries_repository.dart';
import 'package:reborn_app/features/entries/data/in_memory_entries_repository.dart';
import 'package:reborn_app/features/entries/data/supabase_entries_repository.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

const _id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
final _time = DateTime.parse('2026-12-14T23:30:00Z');

Map<String, dynamic> _row({String id = _id, bool analyzed = true}) => {
  'id': id,
  'body': '친구와 산책했다',
  'emotion': 'joy',
  'intensity': 5,
  'score': 5,
  'factors': ['친구', '산책'],
  'created_at': _time.toIso8601String(),
  'analysis_status': analyzed ? 'done' : 'pending',
  'analysis_keywords': analyzed ? ['산책'] : null,
  'analyzed_at': analyzed ? _time.toIso8601String() : null,
  'ai_feedback': analyzed
      ? {
          'comment': '좋은 시간을 보냈네요.',
          'suggestions': ['다시 산책하기'],
          'created_at': _time.toIso8601String(),
        }
      : null,
};

class _Gateway implements SupabaseEntriesGateway {
  @override
  String? userId = 'user-a';
  List<Map<String, dynamic>> rows = [];
  Map<String, dynamic>? row;
  final ranges = <(int, int)>[];
  final calls = <String>[];
  Map<String, dynamic>? inserted;
  Map<String, dynamic>? updated;
  Map<String, dynamic>? feedback;
  Object? error;

  void _call(String name) {
    calls.add(name);
    if (error case final e?) throw e;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchPage(int from, int to) async {
    _call('list');
    ranges.add((from, to));
    return rows.skip(from).take(to - from + 1).toList();
  }

  @override
  Future<Map<String, dynamic>?> fetchEntry(String id) async {
    _call('get:$id');
    return row;
  }

  @override
  Future<Map<String, dynamic>> insertEntry(Map<String, dynamic> values) async {
    _call('insert');
    inserted = values;
    return {..._row(analyzed: false), ...values};
  }

  @override
  Future<void> updateEntry(String id, Map<String, dynamic> values) async {
    _call('update:$id');
    updated = values;
  }

  @override
  Future<void> upsertFeedback(Map<String, dynamic> values) async {
    _call('feedback');
    feedback = values;
  }

  @override
  Future<void> deleteFeedback(String id) async => _call('clear:$id');
  @override
  Future<void> deleteEntry(String id) async => _call('delete:$id');
  @override
  Future<void> deleteEntries(String userId) async => _call('deleteAll:$userId');
}

void main() {
  late _Gateway gateway;
  late SupabaseEntriesRepository repo;
  setUp(() {
    gateway = _Gateway();
    repo = SupabaseEntriesRepository(gateway);
  });

  test('joined feedback와 분석 결과를 읽고 UTC를 기기 시각으로 바꾼다', () async {
    gateway.row = _row();
    final e = (await repo.get(_id))!;
    expect(e.emotion, Emotion.joy);
    expect(e.intensity, 5);
    expect(e.score, 5);
    expect(e.factors, ['친구', '산책']);
    expect(e.createdAt, _time.toLocal());
    expect(e.createdAt.isUtc, isFalse);
    expect(e.analysisStatus, AnalysisStatus.done);
    expect(e.analysis!.keywords, ['산책']);
    expect(e.analysis!.analyzedAt.isUtc, isFalse);
    expect(e.feedback!.comment, '좋은 시간을 보냈네요.');
    expect(e.feedback!.suggestions, ['다시 산책하기']);
    expect(e.feedback!.createdAt.isUtc, isFalse);
  });

  test('기록 없음·분석 없음·피드백 없음·예전 알림 ID를 처리한다', () async {
    expect(await repo.get(_id), isNull);
    gateway.row = _row(analyzed: false);
    expect((await repo.get(_id))!.analysis, isNull);
    gateway.row = {..._row(), 'ai_feedback': null, 'analysis_keywords': null};
    final e = (await repo.get(_id))!;
    expect(e.feedback, isNull);
    expect(e.analysis!.keywords, isEmpty);
    gateway.calls.clear();
    expect(await repo.get('e1000'), isNull);
    expect(gateway.calls, isEmpty);
  });

  test('1000행을 넘어도 페이지 끝까지 읽고 빈 목록도 처리한다', () async {
    expect(await repo.list(), isEmpty);
    gateway.ranges.clear();
    gateway.rows = List.generate(1001, (i) => _row(id: '$i'));
    final all = await repo.list();
    expect(all.length, 1001);
    expect(all.first.id, '0');
    expect(all.last.id, '1000');
    expect(gateway.ranges, [(0, 999), (1000, 1999)]);
  });

  test('새 기록은 UTC와 enum 이름으로 보내며 user_id·샘플을 보내지 않는다', () async {
    final e = await repo.create(
      body: '내용',
      emotion: Emotion.love,
      intensity: 4,
      score: 4,
      createdAt: _time.toLocal(),
      factors: ['친구'],
    );
    expect(gateway.inserted, {
      'body': '내용',
      'emotion': 'love',
      'intensity': 4,
      'score': 4,
      'created_at': _time.toIso8601String(),
      'factors': ['친구'],
    });
    expect(e.id, _id);
    expect(e.analysisStatus, AnalysisStatus.pending);
    expect(e.analysis, isNull);
  });

  test('새 기록에 규칙 분석 결과를 함께 담아 한 번에 보낸다', () async {
    final e = await repo.create(
      body: '내용',
      emotion: Emotion.love,
      intensity: 4,
      score: 4,
      createdAt: _time.toLocal(),
      factors: ['친구'],
      analysis: EntryAnalysis(keywords: ['친구'], analyzedAt: _time.toLocal()),
    );
    expect(gateway.calls, ['insert']);
    expect(gateway.inserted!['analysis_keywords'], ['친구']);
    expect(gateway.inserted!['analyzed_at'], _time.toIso8601String());
    expect(gateway.inserted!.containsKey('analysis_status'), isFalse);
    expect(e.analysisStatus, AnalysisStatus.pending);
    expect(e.analysis!.keywords, ['친구']);
  });

  test('요인 이름 수정은 feedback을 먼저 upsert하고 분석·코멘트를 보존한다', () async {
    gateway.row = _row();
    final e = (await repo.get(_id))!.copyWith(factors: ['동료']);
    gateway.calls.clear();
    await repo.update(e);
    expect(gateway.calls, ['feedback', 'update:$_id']);
    expect(gateway.feedback, {
      'entry_id': _id,
      'comment': '좋은 시간을 보냈네요.',
      'suggestions': ['다시 산책하기'],
      'created_at': _time.toIso8601String(),
    });
    expect(gateway.updated!['analysis_status'], 'done');
    expect(gateway.updated!['analysis_keywords'], ['산책']);
    expect(gateway.updated!['analyzed_at'], _time.toIso8601String());
    expect(gateway.updated!['factors'], ['동료']);
    expect(gateway.updated!.containsKey('user_id'), isFalse);
  });

  test('분석을 초기화하면 기록 수정 뒤 예전 feedback을 삭제한다', () async {
    gateway.row = _row(analyzed: false);
    await repo.update((await repo.get(_id))!);
    expect(gateway.calls, ['get:$_id', 'update:$_id', 'clear:$_id']);
    expect(gateway.updated!['analysis_keywords'], isNull);
    expect(gateway.updated!['analyzed_at'], isNull);
  });

  test('삭제는 id로, 전체 삭제는 현재 사용자로 제한한다', () async {
    await repo.delete(_id);
    await repo.deleteAll();
    gateway.userId = 'user-b';
    await repo.deleteAll();
    expect(gateway.calls, [
      'delete:$_id',
      'deleteAll:user-a',
      'deleteAll:user-b',
    ]);
    gateway.userId = null;
    await expectLater(repo.deleteAll(), throwsStateError);
    expect(gateway.calls.length, 3);
  });

  test('각 요청 실패를 숨기지 않고 원래 예외로 전달한다', () async {
    gateway.row = _row();
    final entry = (await repo.get(_id))!;
    final failure = StateError('network');
    gateway.error = failure;
    for (final request in <Future<Object?> Function()>[
      () => repo.list(),
      () => repo.get(_id),
      () => repo.create(
        body: 'x',
        emotion: Emotion.joy,
        intensity: 1,
        score: 1,
        createdAt: _time,
      ),
      () async {
        await repo.update(entry);
        return null;
      },
      () async {
        await repo.delete(_id);
        return null;
      },
      () async {
        await repo.deleteAll();
        return null;
      },
    ]) {
      await expectLater(request(), throwsA(same(failure)));
    }
  });

  test('provider는 서버·둘러보기·테스트 저장소를 구분하고 계정 변경 때 재생성한다', () async {
    final offline = ProviderContainer();
    addTearDown(offline.dispose);
    expect(
      offline.read(entriesRepositoryProvider),
      isA<InMemoryEntriesRepository>(),
    );
    final client = SupabaseClient(
      'http://localhost:1',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);
    final c = ProviderContainer(
      overrides: [supabaseClientProvider.overrideWithValue(client)],
    );
    addTearDown(c.dispose);
    final first = c.read(entriesRepositoryProvider);
    expect(first, isA<CachedEntriesRepository>());
    c.read(dataOwnerProvider.notifier).set('b@reborn.app');
    final owner = c.read(entriesRepositoryProvider);
    expect(owner, isNot(same(first)));
    // 같은 계정으로 로그아웃 후 다시 로그인해도 받아 둔 목록을 버리고 서버에서 다시 받는다.
    c.read(sessionProvider.notifier).set(const AuthUser(email: 'b@reborn.app'));
    final signedIn = c.read(entriesRepositoryProvider);
    expect(signedIn, isNot(same(owner)));
    c.read(sessionProvider.notifier).set(null);
    final signedOut = c.read(entriesRepositoryProvider);
    expect(signedOut, isNot(same(signedIn)));
    c.read(sessionProvider.notifier).set(const AuthUser(email: 'b@reborn.app'));
    expect(c.read(entriesRepositoryProvider), isNot(same(signedOut)));
    c.read(guestModeProvider.notifier).set(true);
    final guest = c.read(entriesRepositoryProvider);
    expect(guest, isA<InMemoryEntriesRepository>());
    expect(await guest.list(), isEmpty);
  });
}

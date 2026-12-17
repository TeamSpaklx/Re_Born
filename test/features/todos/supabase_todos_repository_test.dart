import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/guest_mode.dart';
import 'package:reborn_app/features/auth/models/auth_user.dart';
import 'package:reborn_app/features/auth/presentation/auth_providers.dart';
import 'package:reborn_app/features/todos/data/cached_todos_repository.dart';
import 'package:reborn_app/features/todos/data/in_memory_todos_repository.dart';
import 'package:reborn_app/features/todos/data/supabase_todos_repository.dart';
import 'package:reborn_app/features/todos/models/todo.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

const _id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _entryId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
final _time = DateTime.parse('2026-12-14T23:30:00Z');

Map<String, dynamic> _row({String id = _id}) => {
  'id': id,
  'title': '산책하기',
  'done': true,
  'done_at': _time.toIso8601String(),
  'source': 'suggestion',
  'entry_id': _entryId,
  'created_at': _time.toIso8601String(),
  'remind_at': _time.add(const Duration(hours: 1)).toIso8601String(),
};

class _Gateway implements SupabaseTodosGateway {
  @override
  String? userId = 'user-a';
  List<Map<String, dynamic>> rows = [];
  final ranges = <(int, int)>[];
  final calls = <String>[];
  Map<String, dynamic>? inserted;
  Map<String, dynamic>? updated;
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
  Future<Map<String, dynamic>> insertTodo(Map<String, dynamic> values) async {
    _call('insert');
    inserted = values;
    return {..._row(), 'done': false, 'done_at': null, ...values};
  }

  @override
  Future<void> updateTodo(String id, Map<String, dynamic> values) async {
    _call('update:$id');
    updated = values;
  }

  @override
  Future<void> deleteTodo(String id) async => _call('delete:$id');
  @override
  Future<void> deleteTodos(String userId) async => _call('deleteAll:$userId');
}

void main() {
  late _Gateway gateway;
  late SupabaseTodosRepository repo;
  setUp(() {
    gateway = _Gateway();
    repo = SupabaseTodosRepository(gateway);
  });

  test('할 일과 기록 연결·완료·알림 시각을 기기 시각으로 읽는다', () async {
    gateway.rows = [_row()];
    final todo = (await repo.list()).single;
    expect(todo.id, _id);
    expect(todo.title, '산책하기');
    expect(todo.done, isTrue);
    expect(todo.source, TodoSource.suggestion);
    expect(todo.entryId, _entryId);
    expect(todo.createdAt, _time.toLocal());
    expect(todo.createdAt.isUtc, isFalse);
    expect(todo.doneAt, _time.toLocal());
    expect(todo.doneAt!.isUtc, isFalse);
    expect(todo.remindAt, _time.add(const Duration(hours: 1)).toLocal());
    expect(todo.remindAt!.isUtc, isFalse);
  });

  test('미완료·알림 없음·삭제된 기록의 null 값을 읽는다', () async {
    gateway.rows = [
      {
        ..._row(),
        'done': false,
        'done_at': null,
        'remind_at': null,
        'entry_id': null,
        'source': 'manual',
      },
    ];
    final todo = (await repo.list()).single;
    expect(todo.done, isFalse);
    expect(todo.doneAt, isNull);
    expect(todo.remindAt, isNull);
    expect(todo.entryId, isNull);
    expect(todo.source, TodoSource.manual);
  });

  test('빈 목록과 1000행 경계를 넘는 목록을 끝까지 읽는다', () async {
    expect(await repo.list(), isEmpty);
    gateway.ranges.clear();
    gateway.rows = List.generate(1001, (i) => _row(id: '$i'));
    final todos = await repo.list();
    expect(todos.length, 1001);
    expect(todos.first.id, '0');
    expect(todos.last.id, '1000');
    expect(gateway.ranges, [(0, 999), (1000, 1999)]);
  });

  test('직접 추가는 기본 source와 null 알림을 보내며 user_id·샘플을 보내지 않는다', () async {
    final todo = await repo.create(title: '쉬기', createdAt: _time.toLocal());
    expect(gateway.inserted, {
      'title': '쉬기',
      'created_at': _time.toIso8601String(),
      'source': 'manual',
      'entry_id': null,
      'remind_at': null,
    });
    expect(todo.id, _id);
    expect(todo.done, isFalse);
    expect(todo.doneAt, isNull);
  });

  test('AI 제안 추가는 기록 ID와 알림 시각을 UTC로 보낸다', () async {
    final todo = await repo.create(
      title: '산책하기',
      createdAt: _time.toLocal(),
      source: TodoSource.suggestion,
      entryId: _entryId,
      remindAt: _time.toLocal(),
    );
    expect(gateway.inserted!['entry_id'], _entryId);
    expect(gateway.inserted!['source'], 'suggestion');
    expect(gateway.inserted!['remind_at'], _time.toIso8601String());
    expect(todo.entryId, _entryId);
    expect(todo.source, TodoSource.suggestion);
    expect(todo.remindAt, _time.toLocal());
  });

  test('수정은 제목·완료·완료 시각·알림 시각만 보내고 해제 시 null을 보낸다', () async {
    final todo = Todo(
      id: _id,
      title: '수정',
      createdAt: _time,
      done: true,
      doneAt: _time.toLocal(),
      remindAt: _time.toLocal(),
      entryId: _entryId,
      source: TodoSource.suggestion,
    );
    await repo.update(todo);
    expect(gateway.calls, ['update:$_id']);
    expect(gateway.updated, {
      'title': '수정',
      'done': true,
      'done_at': _time.toIso8601String(),
      'remind_at': _time.toIso8601String(),
    });
    await repo.update(todo.copyWith(done: false, clearRemindAt: true));
    expect(gateway.updated, {
      'title': '수정',
      'done': false,
      'done_at': null,
      'remind_at': null,
    });
  });

  test('로그인 전 알림 정리는 서버 요청 없이 빈 목록을 받는다', () async {
    gateway.userId = null;
    expect(await repo.list(), isEmpty);
    expect(gateway.calls, isEmpty);
  });

  test('단일 삭제와 사용자별 전체 삭제·로그아웃 차단', () async {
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

  test('목록·추가·수정·삭제 실패는 원래 예외로 전달한다', () async {
    final failure = StateError('network');
    gateway.error = failure;
    final todo = Todo(id: _id, title: '쉬기', createdAt: _time);
    for (final request in <Future<Object?> Function()>[
      () => repo.list(),
      () => repo.create(title: '쉬기', createdAt: _time),
      () async {
        await repo.update(todo);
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

  test('provider는 서버·둘러보기·테스트를 구분하고 계정 변경 때 재생성한다', () async {
    final offline = ProviderContainer();
    addTearDown(offline.dispose);
    expect(
      offline.read(todosRepositoryProvider),
      isA<InMemoryTodosRepository>(),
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
    final first = c.read(todosRepositoryProvider);
    expect(first, isA<CachedTodosRepository>());
    c.read(dataOwnerProvider.notifier).set('b@reborn.app');
    final owner = c.read(todosRepositoryProvider);
    expect(owner, isNot(same(first)));
    // 같은 계정으로 로그아웃 후 다시 로그인해도 받아 둔 목록을 버리고 서버에서 다시 받는다.
    c.read(sessionProvider.notifier).set(const AuthUser(email: 'b@reborn.app'));
    final signedIn = c.read(todosRepositoryProvider);
    expect(signedIn, isNot(same(owner)));
    c.read(sessionProvider.notifier).set(null);
    final signedOut = c.read(todosRepositoryProvider);
    expect(signedOut, isNot(same(signedIn)));
    c.read(sessionProvider.notifier).set(const AuthUser(email: 'b@reborn.app'));
    expect(c.read(todosRepositoryProvider), isNot(same(signedOut)));
    c.read(guestModeProvider.notifier).set(true);
    final guest = c.read(todosRepositoryProvider);
    expect(guest, isA<InMemoryTodosRepository>());
    expect(await guest.list(), isEmpty);
  });
}

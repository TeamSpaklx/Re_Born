import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../models/todo.dart';
import 'todos_repository.dart';

/// 네트워크 없는 테스트를 위한 Supabase 접근 지점.
abstract interface class SupabaseTodosGateway {
  String? get userId;
  Future<List<Map<String, dynamic>>> fetchPage(int from, int to);
  Future<Map<String, dynamic>> insertTodo(Map<String, dynamic> values);
  Future<void> updateTodo(String id, Map<String, dynamic> values);
  Future<void> deleteTodo(String id);
  Future<void> deleteTodos(String userId);
}

class SupabaseTodosClientGateway implements SupabaseTodosGateway {
  SupabaseTodosClientGateway(this._client);
  final SupabaseClient _client;

  @override
  String? get userId => _client.auth.currentUser?.id;

  @override
  Future<List<Map<String, dynamic>>> fetchPage(int from, int to) => _client
      .from('todos')
      .select()
      .order('created_at', ascending: false)
      .order('id')
      .range(from, to);

  @override
  Future<Map<String, dynamic>> insertTodo(Map<String, dynamic> values) =>
      _client.from('todos').insert(values).select().single();

  @override
  Future<void> updateTodo(String id, Map<String, dynamic> values) async {
    await _client.from('todos').update(values).eq('id', id);
  }

  @override
  Future<void> deleteTodo(String id) async {
    await _client.from('todos').delete().eq('id', id);
  }

  @override
  Future<void> deleteTodos(String userId) async {
    await _client.from('todos').delete().eq('user_id', userId);
  }
}

/// BACKEND_SPEC 5.3: 저장·조회만 담당하며, 기기 알림 예약은 호출자가 처리한다.
class SupabaseTodosRepository implements TodosRepository {
  SupabaseTodosRepository(this._gateway);
  final SupabaseTodosGateway _gateway;
  static const _pageSize = 1000;

  static String? _utc(DateTime? value) => value?.toUtc().toIso8601String();
  static DateTime _local(String value) => DateTime.parse(value).toLocal();

  static Todo _fromRow(Map<String, dynamic> row) {
    final doneAt = row['done_at'] as String?;
    final remindAt = row['remind_at'] as String?;
    return Todo(
      id: row['id'] as String,
      title: row['title'] as String,
      createdAt: _local(row['created_at'] as String),
      done: row['done'] as bool,
      doneAt: doneAt == null ? null : _local(doneAt),
      source: TodoSource.values.byName(row['source'] as String),
      entryId: row['entry_id'] as String?,
      remindAt: remindAt == null ? null : _local(remindAt),
    );
  }

  @override
  Future<List<Todo>> list() async {
    // 로그인 전 둘러보기 전환도 알림 정리를 거친다. 세션이 없으면 조회할 본인 행이 없다.
    if (_gateway.userId == null) return const [];
    final todos = <Todo>[];
    for (var from = 0; ; from += _pageSize) {
      final rows = await _gateway.fetchPage(from, from + _pageSize - 1);
      todos.addAll(rows.map(_fromRow));
      if (rows.length < _pageSize) return todos;
    }
  }

  @override
  Future<Todo> create({
    required String title,
    required DateTime createdAt,
    TodoSource source = TodoSource.manual,
    String? entryId,
    DateTime? remindAt,
  }) async => _fromRow(
    await _gateway.insertTodo({
      'title': title,
      'created_at': _utc(createdAt),
      'source': source.name,
      'entry_id': entryId,
      'remind_at': _utc(remindAt),
    }),
  );

  @override
  Future<void> update(Todo todo) => _gateway.updateTodo(todo.id, {
    'title': todo.title,
    'done': todo.done,
    // null을 생략하면 체크 해제나 알림 제거가 DB에 반영되지 않는다.
    'done_at': _utc(todo.doneAt),
    'remind_at': _utc(todo.remindAt),
  });

  @override
  Future<void> delete(String id) => _gateway.deleteTodo(id);

  @override
  Future<void> deleteAll() async {
    final userId = _gateway.userId;
    if (userId == null) throw StateError('체크리스트 전체 삭제에는 로그인이 필요합니다.');
    await _gateway.deleteTodos(userId);
  }
}

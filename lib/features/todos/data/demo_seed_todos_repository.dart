import '../models/todo.dart';
import 'in_memory_todos_repository.dart';
import 'todos_repository.dart';

/// 시연용 체크리스트 저장소: 샘플 할 일(메모리) 위에 실제 저장소의 할 일을 합쳐 보여 준다.
/// 새 할 일은 실제 저장소에 저장하고, 샘플 할 일은 메모리 안에서만 바뀐다.
class DemoSeedTodosRepository implements TodosRepository {
  DemoSeedTodosRepository({
    required TodosRepository real,
    required List<Todo> seed,
    required Set<String> seedEntryIds,
  }) : _real = real,
       _seedIds = {for (final t in seed) t.id},
       _seedEntryIds = seedEntryIds,
       _seed = InMemoryTodosRepository(initial: seed);

  final TodosRepository _real;
  final InMemoryTodosRepository _seed;
  final Set<String> _seedIds;
  final Set<String> _seedEntryIds;

  @override
  Future<List<Todo>> list() async {
    final result = [...await _real.list(), ...await _seed.list()]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(result);
  }

  /// 샘플 기록에서 만든 할 일은 실제 기록 id가 없으므로 연결 없이 저장한다.
  @override
  Future<Todo> create({
    required String title,
    required DateTime createdAt,
    TodoSource source = TodoSource.manual,
    String? entryId,
    DateTime? remindAt,
  }) => _real.create(
    title: title,
    createdAt: createdAt,
    source: source,
    entryId: _seedEntryIds.contains(entryId) ? null : entryId,
    remindAt: remindAt,
  );

  @override
  Future<void> update(Todo todo) =>
      _seedIds.contains(todo.id) ? _seed.update(todo) : _real.update(todo);

  @override
  Future<void> delete(String id) =>
      _seedIds.contains(id) ? _seed.delete(id) : _real.delete(id);

  @override
  Future<void> deleteAll() async {
    await _real.deleteAll();
    await _seed.deleteAll();
  }
}

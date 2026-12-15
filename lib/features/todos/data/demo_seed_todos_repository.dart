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

  /// 샘플 기록에서 만든 실제 할 일의 id → 샘플 기록 id. 서버에는 연결 없이 저장하지만,
  /// 화면은 기록 id와 제목으로 "이미 담은 제안"을 알아보므로 목록에서는 연결을 되돌려 보여 준다.
  final _linkedSeedEntry = <String, String>{};

  @override
  Future<List<Todo>> list() async {
    final real = [
      for (final t in await _real.list())
        _linkedSeedEntry.containsKey(t.id) ? _withEntry(t) : t,
    ];
    final result = [...real, ...await _seed.list()]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(result);
  }

  /// 샘플 기록에서 만든 할 일은 실제 기록 id가 없으므로 서버에는 연결 없이 저장하고,
  /// 앱 안에서만 샘플 기록과의 연결을 기억한다.
  @override
  Future<Todo> create({
    required String title,
    required DateTime createdAt,
    TodoSource source = TodoSource.manual,
    String? entryId,
    DateTime? remindAt,
  }) async {
    final fromSeed = entryId != null && _seedEntryIds.contains(entryId);
    final todo = await _real.create(
      title: title,
      createdAt: createdAt,
      source: source,
      entryId: fromSeed ? null : entryId,
      remindAt: remindAt,
    );
    if (!fromSeed) return todo;
    _linkedSeedEntry[todo.id] = entryId;
    return _withEntry(todo);
  }

  Todo _withEntry(Todo t) => Todo(
    id: t.id,
    title: t.title,
    createdAt: t.createdAt,
    done: t.done,
    doneAt: t.doneAt,
    source: t.source,
    entryId: _linkedSeedEntry[t.id],
    remindAt: t.remindAt,
  );

  @override
  Future<void> update(Todo todo) =>
      _seedIds.contains(todo.id) ? _seed.update(todo) : _real.update(todo);

  @override
  Future<void> delete(String id) {
    _linkedSeedEntry.remove(id);
    return _seedIds.contains(id) ? _seed.delete(id) : _real.delete(id);
  }

  @override
  Future<void> deleteAll() async {
    _linkedSeedEntry.clear();
    await _real.deleteAll();
    await _seed.deleteAll();
  }
}

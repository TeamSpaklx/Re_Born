import '../models/todo.dart';
import 'todos_repository.dart';

/// 서버 체크리스트 저장소 앞에 두는 기억 층. 방식은 `CachedEntriesRepository`와 같다.
///
/// 목록은 처음 한 번만 받고, 이 앱에서 추가·체크·고치기·삭제한 것은 받아 둔 목록에 바로 반영한다.
/// 다른 기기에서 바꾼 체크리스트는 앱을 다시 켜거나 다시 로그인해야 보인다.
/// 쓰기에 실패하면 기억을 버리고 다음에 다시 받는다.
class CachedTodosRepository implements TodosRepository {
  CachedTodosRepository(this._source);

  final TodosRepository _source;
  Future<List<Todo>>? _items;

  static int _order(Todo a, Todo b) {
    final byTime = b.createdAt.compareTo(a.createdAt);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  }

  Future<List<Todo>> _load() => _items ??= _source
      .list()
      .then((items) => [...items]..sort(_order))
      .onError((Object error, stack) {
        _items = null;
        Error.throwWithStackTrace(error, stack);
      });

  Future<void> _patch(void Function(List<Todo> items) change) async {
    final pending = _items;
    if (pending == null) return;
    try {
      final items = await pending;
      change(items);
      items.sort(_order);
    } catch (_) {}
  }

  static void _put(List<Todo> items, Todo todo) {
    items
      ..removeWhere((t) => t.id == todo.id)
      ..add(todo);
  }

  Future<T> _write<T>(Future<T> Function() request) async {
    try {
      return await request();
    } catch (_) {
      _items = null;
      rethrow;
    }
  }

  @override
  Future<List<Todo>> list() async => List.unmodifiable(await _load());

  @override
  Future<Todo> create({
    required String title,
    required DateTime createdAt,
    TodoSource source = TodoSource.manual,
    String? entryId,
    DateTime? remindAt,
  }) async {
    final created = await _write(
      () => _source.create(
        title: title,
        createdAt: createdAt,
        source: source,
        entryId: entryId,
        remindAt: remindAt,
      ),
    );
    await _patch((items) => _put(items, created));
    return created;
  }

  @override
  Future<void> update(Todo todo) async {
    await _write(() => _source.update(todo));
    await _patch((items) => _put(items, todo));
  }

  @override
  Future<void> delete(String id) async {
    await _write(() => _source.delete(id));
    await _patch((items) => items.removeWhere((t) => t.id == id));
  }

  @override
  Future<void> deleteAll() async {
    await _write(_source.deleteAll);
    _items = Future.value(<Todo>[]);
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/todos/data/cached_todos_repository.dart';
import 'package:reborn_app/features/todos/data/in_memory_todos_repository.dart';
import 'package:reborn_app/features/todos/models/todo.dart';

class _Source extends InMemoryTodosRepository {
  _Source({super.initial});

  var lists = 0;
  Object? error;

  @override
  Future<List<Todo>> list() async {
    lists++;
    if (error case final e?) throw e;
    return super.list();
  }

  @override
  Future<void> update(Todo todo) async {
    if (error case final e?) throw e;
    return super.update(todo);
  }
}

void main() {
  final t = DateTime(2026, 12, 17, 9);
  late _Source source;
  late CachedTodosRepository repo;

  setUp(() {
    source = _Source(
      initial: [
        Todo(id: 'a', title: '산책', createdAt: t),
        Todo(
          id: 'b',
          title: '물 마시기',
          createdAt: t.add(const Duration(hours: 1)),
        ),
      ],
    );
    repo = CachedTodosRepository(source);
  });

  test('목록은 처음 한 번만 받고, 동시에 불러도 요청은 하나다', () async {
    final both = await Future.wait([repo.list(), repo.list()]);
    await repo.list();
    expect(source.lists, 1);
    expect(both.first.map((e) => e.id), ['b', 'a']);
  });

  test('추가·체크·삭제는 다시 받지 않고 목록에 바로 반영된다', () async {
    await repo.list();
    final added = await repo.create(
      title: '일기 쓰기',
      createdAt: t.add(const Duration(hours: 2)),
    );
    expect((await repo.list()).first.id, added.id);

    await repo.update(added.copyWith(done: true, doneAt: t));
    expect((await repo.list()).first.done, isTrue);

    await repo.delete('a');
    expect((await repo.list()).map((e) => e.id), [added.id, 'b']);
    expect(source.lists, 1);
  });

  test('전체 삭제 뒤에는 빈 목록을 서버에 다시 묻지 않는다', () async {
    await repo.list();
    await repo.deleteAll();
    expect(await repo.list(), isEmpty);
    expect(source.lists, 1);
  });

  test('목록 받기에 실패하면 기억하지 않고 다음에 다시 받는다', () async {
    source.error = StateError('network');
    await expectLater(repo.list(), throwsStateError);
    source.error = null;
    expect(await repo.list(), hasLength(2));
    expect(source.lists, 2);
  });

  test('쓰기에 실패하면 예외를 그대로 넘기고 다음에 다시 받는다', () async {
    final a = (await repo.list()).last;
    source.error = StateError('network');
    await expectLater(repo.update(a.copyWith(done: true)), throwsStateError);
    source.error = null;
    expect((await repo.list()).last.done, isFalse);
    expect(source.lists, 2);
  });
}

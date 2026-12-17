import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/entries/data/cached_entries_repository.dart';
import 'package:reborn_app/features/entries/data/in_memory_entries_repository.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';

/// 서버 저장소 대신 쓰는 메모리 저장소. 몇 번 불렸는지와 실패를 흉내 낸다.
class _Source extends InMemoryEntriesRepository {
  _Source({super.initial});

  var lists = 0;
  var gets = 0;
  Object? error;

  void _maybeFail() {
    if (error case final e?) throw e;
  }

  @override
  Future<List<Entry>> list() async {
    lists++;
    _maybeFail();
    return super.list();
  }

  @override
  Future<Entry?> get(String id) async {
    gets++;
    _maybeFail();
    return super.get(id);
  }

  @override
  Future<void> update(Entry entry) async {
    _maybeFail();
    return super.update(entry);
  }
}

Entry _entry(String id, DateTime at) => Entry(
  id: id,
  body: '본문 $id',
  emotion: Emotion.joy,
  intensity: 3,
  score: 3,
  createdAt: at,
);

void main() {
  final t = DateTime(2026, 12, 17, 9);
  late _Source source;
  late CachedEntriesRepository repo;

  setUp(() {
    source = _Source(
      initial: [_entry('a', t), _entry('b', t.add(const Duration(hours: 1)))],
    );
    repo = CachedEntriesRepository(source);
  });

  test('목록은 처음 한 번만 받고, 동시에 불러도 요청은 하나다', () async {
    final both = await Future.wait([repo.list(), repo.list()]);
    await repo.list();
    expect(source.lists, 1);
    expect(both.first.map((e) => e.id), ['b', 'a']);
  });

  test('받아 둔 목록이 있으면 한 건 조회도 서버에 묻지 않는다', () async {
    await repo.list();
    expect((await repo.get('a'))!.body, '본문 a');
    expect(source.gets, 0);
  });

  test('받아 둔 목록에 없는 id는 서버에 물어본다', () async {
    await repo.list();
    expect(await repo.get('zzz'), isNull);
    expect(source.gets, 1);
  });

  test('새 기록·수정·삭제는 다시 받지 않고 목록에 바로 반영된다', () async {
    await repo.list();
    final created = await repo.create(
      body: '새 기록',
      emotion: Emotion.love,
      intensity: 4,
      score: 4,
      createdAt: t.add(const Duration(hours: 2)),
    );
    expect((await repo.list()).first.id, created.id);

    await repo.update(created.copyWith(body: '고친 기록'));
    expect((await repo.get(created.id))!.body, '고친 기록');

    await repo.delete('a');
    expect((await repo.list()).map((e) => e.id), [created.id, 'b']);

    expect(source.lists, 1, reason: '바뀐 것만 반영하고 목록 전체를 다시 받지 않는다');
    expect(source.gets, 0);
  });

  test('기록 시각을 바꾸면 목록 순서도 바뀐다', () async {
    final first = (await repo.list()).last; // a (가장 이른 기록)
    await repo.update(
      first.copyWith(createdAt: t.add(const Duration(days: 1))),
    );
    expect((await repo.list()).map((e) => e.id), ['a', 'b']);
  });

  test('목록을 받는 중에 저장해도 같은 기록이 두 번 들어가지 않는다', () async {
    final loading = repo.list();
    final created = await repo.create(
      body: '동시에',
      emotion: Emotion.joy,
      intensity: 1,
      score: 1,
      createdAt: t.add(const Duration(hours: 3)),
    );
    await loading;
    final ids = (await repo.list()).map((e) => e.id).toList();
    expect(ids.where((id) => id == created.id), hasLength(1));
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

  test('쓰기에 실패하면 예외를 그대로 넘기고, 서버 상태를 모르니 다음에 다시 받는다', () async {
    final a = (await repo.list()).last;
    source.error = StateError('network');
    await expectLater(repo.update(a.copyWith(body: 'x')), throwsStateError);
    source.error = null;
    expect((await repo.list()).last.body, '본문 a');
    expect(source.lists, 2);
  });

  test('목록을 받기 전에 쓴 변경은 그대로 서버에만 전달된다', () async {
    await repo.delete('a');
    expect((await repo.list()).map((e) => e.id), ['b']);
    expect(source.lists, 1);
  });
}

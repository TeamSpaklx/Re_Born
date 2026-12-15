import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/analysis/data/sample_data.dart';
import 'package:reborn_app/features/entries/data/demo_seed_entries_repository.dart';
import 'package:reborn_app/features/entries/data/in_memory_entries_repository.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/todos/data/demo_seed_todos_repository.dart';
import 'package:reborn_app/features/todos/data/in_memory_todos_repository.dart';
import 'package:reborn_app/features/todos/models/todo.dart';

void main() {
  final sample = buildSampleData(DateTime(2026, 12, 15, 12));

  group('DemoSeedEntriesRepository', () {
    late InMemoryEntriesRepository real;
    late DemoSeedEntriesRepository repo;

    setUp(() {
      real = InMemoryEntriesRepository();
      repo = DemoSeedEntriesRepository(real: real, seed: sample.entries);
    });

    test('샘플과 실제 기록을 최근 순으로 합쳐 보여 준다', () async {
      final created = await repo.create(
        body: '오늘 발표 시연',
        emotion: Emotion.joy,
        intensity: 3,
        score: 3,
        createdAt: DateTime(2026, 12, 15, 20),
      );

      final all = await repo.list();
      expect(all.length, sample.entries.length + 1);
      expect(all.first.id, created.id);
      expect(
        all.map((e) => e.createdAt),
        orderedEquals(
          [...all.map((e) => e.createdAt)]..sort((a, b) => b.compareTo(a)),
        ),
      );
    });

    test('새 기록은 실제 저장소에만 저장된다', () async {
      await repo.create(
        body: '새 기록',
        emotion: Emotion.joy,
        intensity: 2,
        score: 2,
        createdAt: DateTime(2026, 12, 15, 20),
      );

      expect((await real.list()).length, 1);
    });

    test('샘플 기록을 고치거나 지워도 실제 저장소는 그대로다', () async {
      final seedEntry = sample.entries.last;
      await repo.update(seedEntry.copyWith(body: '고친 본문'));
      expect((await repo.get(seedEntry.id))!.body, '고친 본문');

      await repo.delete(seedEntry.id);
      expect(await repo.get(seedEntry.id), isNull);
      expect(await real.list(), isEmpty);
    });

    test('실제 기록은 실제 저장소에서 읽고 지운다', () async {
      final created = await repo.create(
        body: '지울 기록',
        emotion: Emotion.anxiety,
        intensity: 2,
        score: -2,
        createdAt: DateTime(2026, 12, 15, 20),
      );
      expect((await repo.get(created.id))!.body, '지울 기록');

      await repo.delete(created.id);
      expect(await real.list(), isEmpty);
    });

    test('전체 삭제는 샘플과 실제 기록을 모두 비운다', () async {
      await repo.create(
        body: '기록',
        emotion: Emotion.joy,
        intensity: 1,
        score: 1,
        createdAt: DateTime(2026, 12, 15, 20),
      );
      await repo.deleteAll();
      expect(await repo.list(), isEmpty);
    });
  });

  group('DemoSeedTodosRepository', () {
    late InMemoryTodosRepository real;
    late DemoSeedTodosRepository repo;
    final seedEntryIds = {for (final e in sample.entries) e.id};

    setUp(() {
      real = InMemoryTodosRepository();
      repo = DemoSeedTodosRepository(
        real: real,
        seed: sample.todos,
        seedEntryIds: seedEntryIds,
      );
    });

    test('샘플과 실제 할 일을 함께 보여 주고 새 할 일은 실제 저장소에 저장한다', () async {
      await repo.create(title: '새 할 일', createdAt: DateTime(2026, 12, 15, 20));

      expect((await repo.list()).length, sample.todos.length + 1);
      expect((await real.list()).length, 1);
    });

    test('샘플 기록에서 만든 할 일은 서버에는 연결 없이 저장하고 목록에서는 연결을 유지한다', () async {
      final created = await repo.create(
        title: '제안에서 담기',
        createdAt: DateTime(2026, 12, 15, 20),
        source: TodoSource.suggestion,
        entryId: sample.entries.last.id,
      );

      expect(created.entryId, sample.entries.last.id);
      // 서버(실제 저장소)에는 연결 없이 저장된다.
      expect((await real.list()).single.entryId, isNull);
      // 화면이 "이미 담은 제안"을 알아보도록 목록에서는 샘플 기록과 연결돼 있다.
      final listed = (await repo.list()).firstWhere((t) => t.id == created.id);
      expect(listed.entryId, sample.entries.last.id);
    });

    test('실제 기록에서 만든 할 일은 기록 연결을 유지한다', () async {
      final created = await repo.create(
        title: '제안에서 담기',
        createdAt: DateTime(2026, 12, 15, 20),
        source: TodoSource.suggestion,
        entryId: 'real-entry-uuid',
      );

      expect(created.entryId, 'real-entry-uuid');
    });

    test('샘플 할 일을 고치고 지워도 실제 저장소는 그대로다', () async {
      final seedTodo = sample.todos.first;
      await repo.update(seedTodo.copyWith(done: true));
      expect(
        (await repo.list()).firstWhere((t) => t.id == seedTodo.id).done,
        isTrue,
      );

      await repo.delete(seedTodo.id);
      expect((await repo.list()).any((t) => t.id == seedTodo.id), isFalse);
      expect(await real.list(), isEmpty);
    });
  });
}

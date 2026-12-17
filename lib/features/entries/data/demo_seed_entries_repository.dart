import '../models/emotion.dart';
import '../models/entry.dart';
import 'entries_repository.dart';
import 'in_memory_entries_repository.dart';

/// 시연용 기록 저장소: 샘플 기록(메모리, 앱을 끄면 사라짐) 위에 실제 저장소의 기록을 합쳐 보여 준다.
/// 새로 쓰는 기록은 실제 저장소(Supabase)에 저장되고, 샘플은 실제 저장소에 쓰지 않는다.
/// 샘플 기록을 고치거나 지워도 메모리 안에서만 바뀐다.
class DemoSeedEntriesRepository implements EntriesRepository {
  DemoSeedEntriesRepository({
    required EntriesRepository real,
    required List<Entry> seed,
  }) : _real = real,
       _seedIds = {for (final e in seed) e.id},
       _seed = InMemoryEntriesRepository(initial: seed);

  final EntriesRepository _real;
  final InMemoryEntriesRepository _seed;
  final Set<String> _seedIds;

  @override
  Future<List<Entry>> list() async {
    final result = [...await _real.list(), ...await _seed.list()]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(result);
  }

  @override
  Future<Entry?> get(String id) =>
      _seedIds.contains(id) ? _seed.get(id) : _real.get(id);

  @override
  Future<Entry> create({
    required String body,
    required Emotion emotion,
    required int intensity,
    required int score,
    required DateTime createdAt,
    List<String> factors = const [],
    EntryAnalysis? analysis,
  }) => _real.create(
    body: body,
    emotion: emotion,
    intensity: intensity,
    score: score,
    createdAt: createdAt,
    factors: factors,
    analysis: analysis,
  );

  @override
  Future<void> update(Entry entry) =>
      _seedIds.contains(entry.id) ? _seed.update(entry) : _real.update(entry);

  @override
  Future<void> delete(String id) =>
      _seedIds.contains(id) ? _seed.delete(id) : _real.delete(id);

  @override
  Future<void> deleteAll() async {
    await _real.deleteAll();
    await _seed.deleteAll();
  }

  /// 샘플 기록의 id인지. 실제 저장소에는 없는 id라서 다른 곳에서 참조로 쓰면 안 된다.
  bool isSeedId(String id) => _seedIds.contains(id);
}

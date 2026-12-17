import '../models/emotion.dart';
import '../models/entry.dart';
import 'entries_repository.dart';

/// 서버 기록 저장소 앞에 두는 기억 층.
///
/// 목록은 처음 한 번만 받아 두고, 이 앱에서 저장·수정·삭제한 것은 받아 둔 목록에 바로 반영한다.
/// 그래서 화면들이 데이터가 바뀔 때마다 목록을 다시 불러도 서버 요청이 생기지 않는다.
/// 설정 저장소(`SupabaseSettingsRepository`)와 같은 방식이라, 다른 기기에서 바꾼 기록은
/// 앱을 다시 켜거나 다시 로그인해야 보인다(계정이 바뀌면 provider가 이 저장소를 새로 만든다).
///
/// 쓰기에 실패하면 서버에 어디까지 반영됐는지 알 수 없으므로 기억을 버리고 다음에 다시 받는다.
class CachedEntriesRepository implements EntriesRepository {
  CachedEntriesRepository(this._source);

  final EntriesRepository _source;

  /// 받아 둔 목록(최근 것이 먼저). 받는 중이면 같은 요청을 함께 기다린다.
  Future<List<Entry>>? _items;

  static int _order(Entry a, Entry b) {
    final byTime = b.createdAt.compareTo(a.createdAt);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  }

  Future<List<Entry>> _load() => _items ??= _source
      .list()
      .then((items) => [...items]..sort(_order))
      .onError((Object error, stack) {
        // 실패한 요청은 기억하지 않는다.
        _items = null;
        Error.throwWithStackTrace(error, stack);
      });

  /// 받아 둔(또는 받는 중인) 목록이 있으면 고친다. 없으면 다음 목록 요청이 서버에서 새로 받는다.
  Future<void> _patch(void Function(List<Entry> items) change) async {
    final pending = _items;
    if (pending == null) return;
    try {
      final items = await pending;
      change(items);
      items.sort(_order);
    } catch (_) {
      // 목록 받기가 실패했다면 이미 기억을 버렸다.
    }
  }

  /// 같은 id가 있으면 바꾸고 없으면 넣는다. 받는 중인 목록에 이미 들어 있어도 한 번만 남는다.
  static void _put(List<Entry> items, Entry entry) {
    items
      ..removeWhere((e) => e.id == entry.id)
      ..add(entry);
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
  Future<List<Entry>> list() async => List.unmodifiable(await _load());

  @override
  Future<Entry?> get(String id) async {
    final pending = _items;
    if (pending != null) {
      try {
        for (final entry in await pending) {
          if (entry.id == id) return entry;
        }
      } catch (_) {
        // 목록을 못 받았으면 한 건만 서버에 묻는다.
      }
    }
    return _source.get(id);
  }

  @override
  Future<Entry> create({
    required String body,
    required Emotion emotion,
    required int intensity,
    required int score,
    required DateTime createdAt,
    List<String> factors = const [],
    EntryAnalysis? analysis,
  }) async {
    final created = await _write(
      () => _source.create(
        body: body,
        emotion: emotion,
        intensity: intensity,
        score: score,
        createdAt: createdAt,
        factors: factors,
        analysis: analysis,
      ),
    );
    await _patch((items) => _put(items, created));
    return created;
  }

  @override
  Future<void> update(Entry entry) async {
    await _write(() => _source.update(entry));
    await _patch((items) => _put(items, entry));
  }

  @override
  Future<void> delete(String id) async {
    await _write(() => _source.delete(id));
    await _patch((items) => items.removeWhere((e) => e.id == id));
  }

  @override
  Future<void> deleteAll() async {
    await _write(_source.deleteAll);
    _items = Future.value(<Entry>[]);
  }
}

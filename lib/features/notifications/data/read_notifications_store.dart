import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 읽은 알림 id를 기억하는 곳. 앱을 다시 켜도 읽음 표시가 남아야 해서 기기에 저장한다.
/// 알림 id는 일기 id에서 만들어 계정끼리 겹치지 않으므로 계정별로 나누지 않는다.
abstract interface class ReadNotificationsStore {
  /// 알림 목록을 만들 때 바로 써야 해서 동기로 읽는다.
  Set<String> get ids;

  Future<void> add(String id);
}

/// 테스트·기본값용. 앱을 다시 켜면 비워진다.
class InMemoryReadNotificationsStore implements ReadNotificationsStore {
  final _ids = <String>{};

  @override
  Set<String> get ids => {..._ids};

  @override
  Future<void> add(String id) async => _ids.add(id);
}

/// `shared_preferences`에 저장하는 실제 구현. [create]로 만들어 `main.dart`에서 끼운다.
///
/// 목록에는 최근 알림 20개만 보이고 하루가 지나면 저절로 읽음이 되므로,
/// 끝없이 쌓이지 않게 가장 최근에 읽은 [maxIds]개만 남긴다.
class PrefsReadNotificationsStore implements ReadNotificationsStore {
  PrefsReadNotificationsStore._(this._prefs);

  static const _key = 'read_notification_ids';
  static const maxIds = 100;

  final SharedPreferencesWithCache _prefs;

  static Future<PrefsReadNotificationsStore> create() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(allowList: {_key}),
    );
    return PrefsReadNotificationsStore._(prefs);
  }

  List<String> get _saved => _prefs.getStringList(_key) ?? const [];

  @override
  Set<String> get ids => _saved.toSet();

  @override
  Future<void> add(String id) {
    final next = [..._saved.where((e) => e != id), id];
    final trimmed = next.length > maxIds
        ? next.sublist(next.length - maxIds)
        : next;
    return _prefs.setStringList(_key, trimmed);
  }
}

/// 읽은 알림 저장소. `main.dart`에서 [PrefsReadNotificationsStore]로 바꿔 끼운다.
final readNotificationsStoreProvider = Provider<ReadNotificationsStore>(
  (ref) => InMemoryReadNotificationsStore(),
);

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/notifications/data/read_notifications_store.dart';
import 'package:reborn_app/features/notifications/presentation/notifications_providers.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test('읽은 알림은 저장소를 다시 열어도 남아 있다(앱을 다시 켠 것과 같다)', () async {
    final first = await PrefsReadNotificationsStore.create();
    await first.add('n-1');
    await first.add('n-2');

    final reopened = await PrefsReadNotificationsStore.create();
    expect(reopened.ids, {'n-1', 'n-2'});
  });

  test('같은 알림을 두 번 읽어도 한 번만 남는다', () async {
    final store = await PrefsReadNotificationsStore.create();
    await store.add('n-1');
    await store.add('n-1');

    final reopened = await PrefsReadNotificationsStore.create();
    expect(reopened.ids, {'n-1'});
  });

  test('너무 많이 쌓이면 오래된 것부터 버린다', () async {
    final store = await PrefsReadNotificationsStore.create();
    for (var i = 0; i < PrefsReadNotificationsStore.maxIds + 5; i++) {
      await store.add('n-$i');
    }

    final reopened = await PrefsReadNotificationsStore.create();
    expect(reopened.ids.length, PrefsReadNotificationsStore.maxIds);
    expect(reopened.ids, isNot(contains('n-0')));
    expect(
      reopened.ids,
      contains('n-${PrefsReadNotificationsStore.maxIds + 4}'),
    );
  });

  test('읽음 처리는 저장소에 남고, 새 컨테이너(앱 재시작)에서도 읽음이다', () async {
    final store = await PrefsReadNotificationsStore.create();
    final c1 = ProviderContainer(
      overrides: [readNotificationsStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c1.dispose);
    c1.read(readNotificationsProvider.notifier).markRead('n-1');
    await pumpEventQueue();

    final reopened = await PrefsReadNotificationsStore.create();
    final c2 = ProviderContainer(
      overrides: [readNotificationsStoreProvider.overrideWithValue(reopened)],
    );
    addTearDown(c2.dispose);
    expect(c2.read(readNotificationsProvider), {'n-1'});
  });
}

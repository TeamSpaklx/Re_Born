import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// AI 코멘트 기기 알림의 id. 같은 일기는 같은 id라 코멘트가 다시 오면 알림이 바뀐다.
/// 리마인드(1)·테스트(99)와 겹치지 않게 1000부터 쓴다. 실행마다 값이 같도록 `String.hashCode` 대신
/// FNV-1a(32비트)를 쓰고, 30비트까지 써서 일기끼리 id가 겹칠 일을 거의 없앤다(안드로이드 id는 32비트 int).
int aiCommentNotificationId(String entryId) {
  var hash = 0x811c9dc5;
  for (final unit in entryId.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return 1000 + (hash & 0x3fffffff);
}

/// 체크리스트 시각 알림의 id. AI 코멘트 id(1000~0x400003E7)와 겹치지 않게 0x50000000부터 쓴다.
int todoNotificationId(String todoId) {
  var hash = 0x811c9dc5;
  for (final unit in todoId.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return 0x50000000 + (hash & 0x2fffffff);
}

/// [todoNotificationId] 범위(0x50000000~0x7FFFFFFF)의 알림 id인지. 남은 할 일 알림만 골라 지울 때 쓴다.
bool isTodoNotificationId(int id) => id >= 0x50000000 && id <= 0x7fffffff;

/// 할 일 알림 제목 후보. 본문에는 할 일 이름이 들어간다.
const todoReminderTitles = [
  '할 일 시간이에요',
  '약속한 시간이 됐어요',
  '지금 하기로 한 일이 있어요',
  '이제 시작해 볼까요?',
  '잊지 않으셨죠?',
];

/// 할 일 [todoId]의 알림 제목. id로 고르므로 같은 할 일은 다시 예약해도 같은 문구다.
String todoReminderTitle(String todoId) =>
    todoReminderTitles[todoNotificationId(todoId) % todoReminderTitles.length];

/// 알림을 눌렀을 때 열 일기를 알려 주는 payload.
String aiCommentPayload(String entryId) => 'entry:$entryId';

/// [aiCommentPayload]를 되돌린다. 일기 알림이 아니면 null.
String? entryIdFromPayload(String? payload) {
  const prefix = 'entry:';
  if (payload == null || !payload.startsWith(prefix)) return null;
  final id = payload.substring(prefix.length);
  return id.isEmpty ? null : id;
}

/// OS 알림 권한, 기록 리마인드(매일 정해진 시각의 로컬 알림), AI 코멘트 도착 알림(로컬 알림).
/// 서버·FCM 푸시는 쓰지 않는다(F-10 확장 범위, Firebase 금지).
/// 테스트에서는 가짜로 바꿔 끼운다.
abstract interface class NotificationService {
  /// 알림 권한을 OS에 요청한다(iOS 팝업, 안드로이드 13+ 팝업, 그 아래는 항상 허용). 허용되면 true.
  Future<bool> requestPermission();

  /// 지금 권한이 허용되어 있는지(팝업은 띄우지 않는다).
  Future<bool> hasPermission();

  /// 매일 [hour]:[minute]에 오늘의 기록을 남기도록 알린다(이미 있으면 바꾼다).
  Future<void> scheduleDailyReminder({required int hour, required int minute});

  Future<void> cancelReminder();

  /// 개발 확인용 테스트 알림. [delay]가 0이면 바로, 아니면 그만큼 뒤에 한 번만 울린다.
  /// 소리·배너를 직접 확인하는 용도라 알림 설정 화면의 디버그 항목에서만 부른다.
  Future<void> showTestNotification({Duration delay = Duration.zero});

  /// AI 코멘트가 도착했다고 기기 알림을 띄운다([delay]가 0이면 바로). 문구에 일기·코멘트 내용은 넣지 않는다.
  Future<void> showAiCommentNotification({
    required String entryId,
    Duration delay = Duration.zero,
  });

  /// 체크리스트 할 일 [todoId]를 [at]에 한 번 알린다(이미 있으면 바꾼다). 문구에는 할 일 제목만 넣는다.
  Future<void> scheduleTodoReminder({
    required String todoId,
    required String title,
    required DateTime at,
  });

  /// 할 일 [todoId]의 예약 알림을 취소한다(없으면 아무 일도 없다).
  Future<void> cancelTodoReminder(String todoId);

  /// 예약된 할 일 알림을 모두 취소한다(기록 리마인드·AI 코멘트 알림은 그대로 둔다).
  /// 저장소에서 사라진 할 일의 알림까지 지우려고 앱이 켜질 때 부른다.
  Future<void> cancelAllTodoReminders();

  /// 앱이 켜져 있을 때 알림을 누르면 그 일기 id가 흘러나온다.
  Stream<String> get openedEntryIds;

  /// 알림을 눌러 앱이 처음 켜졌으면 그 일기 id, 아니면 null.
  Future<String?> launchEntryId();
}

/// `flutter_local_notifications` 구현. 알림 문구에는 기록 내용이 들어가지 않는다.
class LocalNotificationService implements NotificationService {
  LocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _opened = StreamController<String>.broadcast();
  bool _ready = false;

  static const _reminderId = 1;
  static const _testId = 99;
  // 안드로이드 알림 채널의 소리는 한 번 만들면 바꿀 수 없어서, 소리를 넣을 때 채널 ID를 새로 만들었다.
  static const _legacyChannelId = 'daily_reminder';
  static const _channelId = 'daily_reminder_v2';
  static const _channelName = '기록 리마인드';

  /// 알림음 파일 이름. 안드로이드는 `android/app/src/main/res/raw/reborn_notification.wav`,
  /// iOS는 `ios/Runner/reborn_notification.wav`에 있다(소문자·밑줄만 쓴다).
  static const _soundName = 'reborn_notification';

  Future<void> _init() async {
    if (_ready) return;
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // 시간대를 못 읽으면 한국 시간으로 둔다(기본 사용자 시간대).
      tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        // 상태바 작은 아이콘은 흰색 단색이어야 한다(컬러 앱 아이콘은 사각형으로 보인다).
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        // 권한은 "알림 켜기"를 눌렀을 때 요청하므로 초기화 때는 묻지 않는다.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final id = entryIdFromPayload(response.payload);
        if (id != null) _opened.add(id);
      },
    );
    await _removeLegacyChannel();
    _ready = true;
  }

  /// 소리 없는 예전 채널이 설정 화면에 남지 않도록 지운다. 실패해도 알림 예약에는 영향이 없다.
  Future<void> _removeLegacyChannel() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.deleteNotificationChannel(channelId: _legacyChannelId);
    } catch (error) {
      debugPrint('예전 알림 채널 삭제 실패: $error');
    }
  }

  /// 알림 기능이 안 되는 환경(권한 거부, 플러그인 없음 등)에서도 앱이 멈추지 않도록 실패는 false/무시로 바꾼다.
  Future<T> _safe<T>(Future<T> Function() action, T fallback) async {
    try {
      return await action();
    } catch (error) {
      debugPrint('알림 서비스 실패: $error');
      return fallback;
    }
  }

  @override
  Future<bool> requestPermission() => _safe(_requestPermission, false);

  @override
  Future<bool> hasPermission() => _safe(_hasPermission, false);

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) => _safe(() => _schedule(hour, minute), null);

  @override
  Future<void> cancelReminder() => _safe(_cancel, null);

  Future<bool> _requestPermission() async {
    await _init();
    if (kIsWeb) return false;
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }
    return false;
  }

  Future<bool> _hasPermission() async {
    await _init();
    if (kIsWeb) return false;
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final options = await ios?.checkPermissions();
      return options?.isEnabled ?? false;
    }
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.areNotificationsEnabled() ?? false;
    }
    return false;
  }

  static const _notificationDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: '정해 둔 시간에 기록을 남기도록 알려 줘요.',
      playSound: true,
      sound: RawResourceAndroidNotificationSound(_soundName),
    ),
    iOS: DarwinNotificationDetails(
      presentSound: true,
      sound: '$_soundName.wav',
    ),
  );

  @override
  Future<void> showTestNotification({Duration delay = Duration.zero}) =>
      _safe(() async {
        await _init();
        const title = '테스트 알림';
        const body = '알림음이 잘 들리나요?';
        if (delay <= Duration.zero) {
          await _plugin.show(
            id: _testId,
            title: title,
            body: body,
            notificationDetails: _notificationDetails,
          );
          return;
        }
        await _plugin.zonedSchedule(
          id: _testId,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.now(tz.local).add(delay),
          notificationDetails: _notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }, null);

  static const _aiCommentDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'ai_comment_v1',
      'AI 코멘트',
      channelDescription: 'AI 코멘트가 도착하면 알려 줘요.',
      playSound: true,
      sound: RawResourceAndroidNotificationSound(_soundName),
    ),
    iOS: DarwinNotificationDetails(
      presentSound: true,
      sound: '$_soundName.wav',
    ),
  );

  @override
  Future<void> showAiCommentNotification({
    required String entryId,
    Duration delay = Duration.zero,
  }) => _safe(() async {
    await _init();
    final id = aiCommentNotificationId(entryId);
    const title = 'AI 코멘트가 도착했어요';
    const body = '방금 남긴 기록에 코멘트를 달았어요. 눌러서 읽어 보세요.';
    final payload = aiCommentPayload(entryId);
    if (delay <= Duration.zero) {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _aiCommentDetails,
        payload: payload,
      );
      return;
    }
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.now(tz.local).add(delay),
      notificationDetails: _aiCommentDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }, null);

  static const _todoDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'todo_reminder_v1',
      '체크리스트 시간',
      channelDescription: '할 일에 정해 둔 시간이 되면 알려 줘요.',
      playSound: true,
      sound: RawResourceAndroidNotificationSound(_soundName),
    ),
    iOS: DarwinNotificationDetails(
      presentSound: true,
      sound: '$_soundName.wav',
    ),
  );

  @override
  Future<void> scheduleTodoReminder({
    required String todoId,
    required String title,
    required DateTime at,
  }) => _safe(() async {
    await _init();
    final when = tz.TZDateTime.from(at, tz.local);
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;
    await _plugin.zonedSchedule(
      id: todoNotificationId(todoId),
      title: todoReminderTitle(todoId),
      body: title,
      scheduledDate: when,
      notificationDetails: _todoDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }, null);

  @override
  Future<void> cancelTodoReminder(String todoId) => _safe(() async {
    await _init();
    await _plugin.cancel(id: todoNotificationId(todoId));
  }, null);

  @override
  Future<void> cancelAllTodoReminders() => _safe(() async {
    await _init();
    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending) {
      if (isTodoNotificationId(request.id)) {
        await _plugin.cancel(id: request.id);
      }
    }
  }, null);

  @override
  Stream<String> get openedEntryIds => _opened.stream;

  /// 알림 탭 스트림을 닫는다(provider가 사라질 때 부른다).
  void dispose() => _opened.close();

  @override
  Future<String?> launchEntryId() => _safe(() async {
    await _init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return entryIdFromPayload(details.notificationResponse?.payload);
  }, null);

  Future<void> _schedule(int hour, int minute) async {
    await _init();
    final now = tz.TZDateTime.now(tz.local);
    var first = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!first.isAfter(now)) first = first.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: _reminderId,
      title: '오늘의 마음을 남겨 볼까요?',
      body: '1분만 천천히 돌아봐요.',
      scheduledDate: first,
      notificationDetails: _notificationDetails,
      // 정확한 알람 권한 없이 대략적인 시각에 울린다(배터리 최적화에 맞춤).
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> _cancel() async {
    await _init();
    await _plugin.cancel(id: _reminderId);
  }
}

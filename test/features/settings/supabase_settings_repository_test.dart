import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/ai_comment/models/ai_feedback.dart';
import 'package:reborn_app/features/entries/models/factor.dart';
import 'package:reborn_app/features/settings/data/supabase_settings_repository.dart';
import 'package:reborn_app/features/settings/models/app_settings.dart';

class _FakeGateway implements SupabaseSettingsGateway {
  String? uid = 'user-1';
  Map<String, dynamic>? row;
  final avatars = <String, List<int>>{};
  final removed = <String>[];
  Object? downloadError;
  Object? fetchError;
  Object? upsertError;
  var fetchCalls = 0;
  var downloadCalls = 0;

  @override
  String? get userId => uid;

  @override
  Future<Map<String, dynamic>?> fetchProfile(String userId) async {
    fetchCalls++;
    if (fetchError case final e?) throw e;
    return row;
  }

  @override
  Future<void> upsertProfile(Map<String, dynamic> values) async {
    if (upsertError case final e?) throw e;
    row = {...?row, ...values};
  }

  @override
  Future<void> uploadAvatar(String key, File file) async =>
      avatars[key] = await file.readAsBytes();

  @override
  Future<Uint8List> downloadAvatar(String key) async {
    downloadCalls++;
    if (downloadError case final e?) throw e;
    return Uint8List.fromList(avatars[key]!);
  }

  @override
  Future<void> removeAvatar(String key) async {
    removed.add(key);
    avatars.remove(key);
  }
}

Map<String, dynamic> _row({String? image}) => {
  'user_id': 'user-1',
  'nickname': '윤재',
  'profile_image': image,
  'comment_tone': 'plain',
  'notification_ai_comment': false,
  'notification_reminder': true,
  'notification_reminder_time': '08:30',
  'notification_todo_reminder': false,
  'custom_factors': [
    {'label': '산책', 'emoji': '🚶'},
  ],
};

void main() {
  late _FakeGateway gateway;
  late Directory dir;
  late SupabaseSettingsRepository repository;

  setUp(() {
    gateway = _FakeGateway();
    dir = Directory.systemTemp.createTempSync('settings_repo');
    repository = SupabaseSettingsRepository(gateway, cacheDirectory: dir);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  File picked(String name) =>
      File('${dir.path}/$name')..writeAsBytesSync([1, 2, 3]);

  test('프로필 행을 설정으로 바꾼다', () async {
    gateway.row = _row();

    final s = await repository.get();

    expect(s.nickname, '윤재');
    expect(s.commentTone, CommentTone.plain);
    expect(s.notifications.aiComment, isFalse);
    expect(s.notifications.reminder, isTrue);
    expect(s.notifications.reminderTime, '08:30');
    expect(s.notifications.todoReminder, isFalse);
    expect(s.customFactors.single.label, '산책');
    expect(s.customFactors.single.emoji, '🚶');
    expect(s.profileImagePath, isNull);
  });

  test('로그인하지 않았거나 행이 없으면 기본값을 돌려주고 쓰지 않는다', () async {
    expect((await repository.get()).nickname, '');

    gateway.uid = null;
    expect((await repository.get()).nickname, '');
    await repository.save(const AppSettings(nickname: 'x'));
    expect(gateway.row, isNull);
  });

  test('설정을 열 이름에 맞춰 저장한다', () async {
    await repository.save(
      const AppSettings(
        nickname: '규리',
        commentTone: CommentTone.plain,
        notifications: NotificationPrefs(reminder: true, reminderTime: '07:05'),
        customFactors: [Factor.custom('산책', emoji: '🚶')],
      ),
    );

    expect(gateway.row, {
      'user_id': 'user-1',
      'nickname': '규리',
      'profile_image': null,
      'comment_tone': 'plain',
      'notification_ai_comment': true,
      'notification_reminder': true,
      'notification_reminder_time': '07:05',
      'notification_todo_reminder': true,
      'custom_factors': [
        {'label': '산책', 'emoji': '🚶'},
      ],
    });
  });

  test('새 사진은 본인 폴더에 올리고, 다시 읽으면 기기 경로를 준다', () async {
    await repository.save(
      AppSettings(nickname: 'a', profileImagePath: picked('p.png').path),
    );

    final key = gateway.row!['profile_image'] as String;
    expect(key, startsWith('user-1/'));
    expect(key, endsWith('.png'));
    expect(gateway.avatars[key], [1, 2, 3]);

    final s = await repository.get();
    expect(File(s.profileImagePath!).readAsBytesSync(), [1, 2, 3]);
  });

  test('받아 둔 사진 경로 그대로 저장하면 다시 올리지 않는다', () async {
    gateway.avatars['user-1/1.jpg'] = [9];
    gateway.row = _row(image: 'user-1/1.jpg');
    final s = await repository.get();

    await repository.save(s.copyWith(nickname: 'b'));

    expect(gateway.row!['profile_image'], 'user-1/1.jpg');
    expect(gateway.avatars.keys, ['user-1/1.jpg']);
    expect(gateway.removed, isEmpty);
  });

  test('사진을 바꾸면 이전 사진을 지운다', () async {
    gateway.avatars['user-1/1.jpg'] = [9];
    gateway.row = _row(image: 'user-1/1.jpg');
    final s = await repository.get();

    await repository.save(s.copyWith(profileImagePath: picked('new.jpg').path));

    expect(gateway.row!['profile_image'], isNot('user-1/1.jpg'));
    expect(gateway.removed, ['user-1/1.jpg']);
  });

  test('기본 캐릭터로 되돌리면 저장된 사진을 지운다', () async {
    gateway.avatars['user-1/1.jpg'] = [9];
    gateway.row = _row(image: 'user-1/1.jpg');
    final s = await repository.get();

    await repository.save(s.copyWith(clearProfileImage: true));

    expect(gateway.row!['profile_image'], isNull);
    expect(gateway.removed, ['user-1/1.jpg']);
  });

  test('사진을 못 받았으면 다른 설정을 저장해도 사진을 지우지 않는다', () async {
    gateway.row = _row(image: 'user-1/1.jpg');
    gateway.downloadError = const SocketException('offline');
    final s = await repository.get();
    expect(s.profileImagePath, isNull);

    await repository.save(s.copyWith(nickname: 'c'));

    expect(gateway.row!['profile_image'], 'user-1/1.jpg');
    expect(gateway.removed, isEmpty);
  });

  test('여러 번 읽어도, 동시에 읽어도 프로필은 한 번만 가져온다', () async {
    gateway.row = _row();

    await Future.wait([repository.get(), repository.get()]);
    await repository.get();

    expect(gateway.fetchCalls, 1);
  });

  test('저장한 값은 다시 가져오지 않고 바로 읽힌다', () async {
    gateway.row = _row();
    final s = await repository.get();

    await repository.save(s.copyWith(nickname: '희경'));
    await repository.save(
      (await repository.get()).copyWith(commentTone: CommentTone.warm),
    );
    final after = await repository.get();

    expect(after.nickname, '희경');
    expect(after.commentTone, CommentTone.warm);
    expect(gateway.fetchCalls, 1);
  });

  test('읽기에 실패하면 기억하지 않고 다시 가져온다', () async {
    gateway.row = _row();
    gateway.fetchError = const SocketException('offline');
    await expectLater(repository.get(), throwsA(isA<SocketException>()));

    gateway.fetchError = null;

    expect((await repository.get()).nickname, '윤재');
  });

  test('저장에 실패하면 서버 값을 다시 가져온다', () async {
    gateway.row = _row();
    final s = await repository.get();
    gateway.upsertError = const SocketException('offline');
    await expectLater(
      repository.save(s.copyWith(nickname: '실패')),
      throwsA(isA<SocketException>()),
    );

    expect((await repository.get()).nickname, '윤재');
    expect(gateway.fetchCalls, 2);
  });

  test('계정이 바뀌면 기억한 값을 쓰지 않는다', () async {
    gateway.row = _row();
    await repository.get();

    gateway.uid = 'user-2';
    gateway.row = _row()..['nickname'] = '하은';

    expect((await repository.get()).nickname, '하은');
  });

  test('동시에 읽어도 사진은 한 번만 내려받는다', () async {
    gateway.avatars['user-1/1.jpg'] = [9];
    gateway.row = _row(image: 'user-1/1.jpg');

    final results = await Future.wait([repository.get(), repository.get()]);

    expect(gateway.downloadCalls, 1);
    for (final s in results) {
      expect(File(s.profileImagePath!).readAsBytesSync(), [9]);
    }
  });
}

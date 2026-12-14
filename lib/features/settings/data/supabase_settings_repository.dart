import 'dart:io';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../../ai_comment/models/ai_feedback.dart';
import '../../entries/models/factor.dart';
import '../models/app_settings.dart';
import 'settings_repository.dart';

/// [SupabaseSettingsRepository]가 쓰는 Supabase 기능만 모은 것. 저장소 테스트를 네트워크 없이 돌린다.
abstract interface class SupabaseSettingsGateway {
  /// 로그인한 사용자 id. 없으면 null.
  String? get userId;

  Future<Map<String, dynamic>?> fetchProfile(String userId);

  Future<void> upsertProfile(Map<String, dynamic> values);

  Future<void> uploadAvatar(String key, File file);

  Future<Uint8List> downloadAvatar(String key);

  Future<void> removeAvatar(String key);
}

class SupabaseSettingsClientGateway implements SupabaseSettingsGateway {
  SupabaseSettingsClientGateway(this._client);

  static const _table = 'profiles';
  static const _bucket = 'avatars';

  final SupabaseClient _client;

  @override
  String? get userId => _client.auth.currentUser?.id;

  @override
  Future<Map<String, dynamic>?> fetchProfile(String userId) =>
      _client.from(_table).select().eq('user_id', userId).maybeSingle();

  @override
  Future<void> upsertProfile(Map<String, dynamic> values) async {
    await _client.from(_table).upsert(values, onConflict: 'user_id');
  }

  @override
  Future<void> uploadAvatar(String key, File file) async {
    await _client.storage.from(_bucket).upload(key, file);
  }

  @override
  Future<Uint8List> downloadAvatar(String key) =>
      _client.storage.from(_bucket).download(key);

  @override
  Future<void> removeAvatar(String key) async {
    await _client.storage.from(_bucket).remove([key]);
  }
}

/// 설정 저장소의 Supabase 구현 (`profiles` 테이블 + `avatars` 버킷, docs/BACKEND_SPEC.md 5.4).
///
/// 앱 화면은 사진을 기기 파일 경로로만 다루므로, 읽을 때는 내려받아 [cacheDirectory]에 두고
/// 저장할 때는 새 경로가 오면 올린다. 파일 이름이 올릴 때마다 달라 캐시는 낡지 않는다.
class SupabaseSettingsRepository implements SettingsRepository {
  SupabaseSettingsRepository(this._gateway, {Directory? cacheDirectory})
    : _cache = cacheDirectory ?? Directory.systemTemp;

  static const _defaults = AppSettings(nickname: '');

  final SupabaseSettingsGateway _gateway;
  final Directory _cache;

  File _cachedPhoto(String key) =>
      File('${_cache.path}/avatar_${key.replaceAll('/', '_')}');

  @override
  Future<AppSettings> get() async {
    final uid = _gateway.userId;
    if (uid == null) return _defaults;
    final row = await _gateway.fetchProfile(uid);
    if (row == null) return _defaults;
    const prefs = NotificationPrefs();
    final key = row['profile_image'] as String?;
    return AppSettings(
      nickname: row['nickname'] as String? ?? '',
      profileImagePath: key == null ? null : await _download(key),
      commentTone:
          CommentTone.values.asNameMap()[row['comment_tone']] ??
          CommentTone.warm,
      notifications: NotificationPrefs(
        aiComment: row['notification_ai_comment'] as bool? ?? prefs.aiComment,
        reminder: row['notification_reminder'] as bool? ?? prefs.reminder,
        reminderTime:
            row['notification_reminder_time'] as String? ?? prefs.reminderTime,
        todoReminder:
            row['notification_todo_reminder'] as bool? ?? prefs.todoReminder,
      ),
      customFactors: [
        for (final f in row['custom_factors'] as List? ?? const [])
          Factor.custom(
            (f as Map)['label'] as String,
            emoji: f['emoji'] as String,
          ),
      ],
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    final uid = _gateway.userId;
    if (uid == null) return;
    final oldKey =
        (await _gateway.fetchProfile(uid))?['profile_image'] as String?;
    final key = await _syncPhoto(uid, oldKey, settings.profileImagePath);
    await _gateway.upsertProfile({
      'user_id': uid,
      'nickname': settings.nickname,
      'profile_image': key,
      'comment_tone': settings.commentTone.name,
      'notification_ai_comment': settings.notifications.aiComment,
      'notification_reminder': settings.notifications.reminder,
      'notification_reminder_time': settings.notifications.reminderTime,
      'notification_todo_reminder': settings.notifications.todoReminder,
      'custom_factors': [
        for (final f in settings.customFactors)
          {'label': f.label, 'emoji': f.emoji},
      ],
    });
    // 프로필이 새 경로를 가리킨 뒤에 이전 파일을 지운다. 지우기에 실패해도 저장은 끝난 것이다.
    if (oldKey != null && oldKey != key) {
      try {
        await _gateway.removeAvatar(oldKey);
      } catch (_) {}
    }
  }

  /// 저장할 사진 경로(버킷 안)를 정한다. 새 파일이면 올린다.
  Future<String?> _syncPhoto(String uid, String? oldKey, String? path) async {
    if (path == null) {
      // 사진을 못 받아 화면에 없었던 것이면, 사용자가 지운 것이 아니므로 그대로 둔다.
      if (oldKey != null && !await _cachedPhoto(oldKey).exists()) return oldKey;
      return null;
    }
    if (oldKey != null && path == _cachedPhoto(oldKey).path) return oldKey;
    final name = path.split('/').last;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : 'jpg';
    final key = '$uid/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _gateway.uploadAvatar(key, File(path));
    return key;
  }

  /// 내려받지 못하면 null(기본 캐릭터). 사진 때문에 설정 전체를 못 읽지는 않게 한다.
  Future<String?> _download(String key) async {
    final file = _cachedPhoto(key);
    try {
      if (!await file.exists()) {
        await file.writeAsBytes(await _gateway.downloadAvatar(key));
      }
      return file.path;
    } catch (_) {
      return null;
    }
  }
}

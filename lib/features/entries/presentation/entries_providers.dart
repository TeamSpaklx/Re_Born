import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../app/data_revision.dart';
import '../../../core/platform/app_foreground.dart';
import '../../ai_comment/models/ai_feedback.dart';
import '../../ai_comment/presentation/feedback_arrival.dart';
import '../models/emotion.dart';
import '../models/entry.dart';

/// 일기 목록(최근 것이 먼저). 데이터가 바뀌면 다시 불러온다.
final entriesProvider = FutureProvider<List<Entry>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(entriesRepositoryProvider).list();
});

/// 일기 한 건. 없으면 null.
final entryProvider = FutureProvider.family<Entry?, String>((ref, id) {
  ref.watch(dataRevisionProvider);
  return ref.watch(entriesRepositoryProvider).get(id);
});

/// 일기 저장·수정·삭제·재분석. 끝나면 목록들이 다시 불러오도록 알린다.
///
/// 저장·수정은 규칙 분석까지 마치고 바로 돌아오고, AI 코멘트는 뒤에서 받아 온다.
/// 코멘트가 도착하면 다시 알려서 결과 화면·상세·홈이 코멘트를 그린다.
class RecordActions {
  RecordActions(this._ref);

  final Ref _ref;

  Future<Entry> save({
    required String body,
    required Emotion emotion,
    required int intensity,
    List<String> factors = const [],
    DateTime? recordedAt,
  }) async {
    final result = await _ref
        .read(analysisServiceProvider)
        .saveEntry(
          body: body.trim(),
          emotion: emotion,
          intensity: intensity,
          factors: factors,
          createdAt: recordedAt,
        );
    _bump();
    unawaited(_requestFeedback(result.id));
    return result;
  }

  Future<Entry> update(Entry edited) async {
    final result = await _ref.read(analysisServiceProvider).updateEntry(edited);
    _bump();
    unawaited(_requestFeedback(result.id));
    return result;
  }

  Future<void> delete(String id) async {
    await _ref.read(analysisServiceProvider).deleteEntry(id);
    _bump();
  }

  Future<void> retryAnalysis(String id) async {
    final tone = await _tone();
    final result = await _ref
        .read(analysisServiceProvider)
        .retryAnalysis(id, tone: tone);
    _bump();
    _announce(result);
  }

  Future<void> _requestFeedback(String id) async {
    final tone = await _tone();
    final result = await _ref
        .read(analysisServiceProvider)
        .requestFeedback(id, tone: tone);
    _bump();
    _announce(result);
  }

  /// 코멘트가 도착했으면 알린다(다른 화면에 있으면 토스트, 앱을 안 보고 있으면 기기 알림).
  void _announce(Entry result) {
    if (result.analysisStatus == AnalysisStatus.done) {
      _ref.read(feedbackArrivalProvider.notifier).arrived(result.id);
      unawaited(_notifyDevice(result.id));
    }
  }

  /// 앱이 뒤에 있고, AI 코멘트 알림이 켜져 있고, OS 권한이 있을 때만 기기 알림을 띄운다
  /// (SPEC F-10, 아니면 앱 안 알림 목록으로만 확인). 실패해도 저장 흐름은 그대로 둔다.
  Future<void> _notifyDevice(String entryId) async {
    try {
      if (_ref.read(appInForegroundProvider)()) return;
      final settings = await _ref.read(settingsRepositoryProvider).get();
      if (!settings.notifications.aiComment) return;
      final service = _ref.read(notificationServiceProvider);
      if (!await service.hasPermission()) return;
      await service.showAiCommentNotification(entryId: entryId);
    } catch (_) {
      // 알림은 덤이다. 실패해도 기록·코멘트에는 영향이 없다.
    }
  }

  Future<CommentTone> _tone() async {
    try {
      return (await _ref.read(settingsRepositoryProvider).get()).commentTone;
    } catch (_) {
      return CommentTone.warm;
    }
  }

  void _bump() => _ref.read(dataRevisionProvider.notifier).bump();
}

final recordActionsProvider = Provider<RecordActions>(RecordActions.new);

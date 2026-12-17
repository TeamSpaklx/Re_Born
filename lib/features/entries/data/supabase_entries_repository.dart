import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../../ai_comment/models/ai_feedback.dart';
import '../models/emotion.dart';
import '../models/entry.dart';
import 'entries_repository.dart';

/// 네트워크 없이 저장소를 검증할 수 있도록 분리한 Supabase 접근 지점.
abstract interface class SupabaseEntriesGateway {
  String? get userId;
  Future<List<Map<String, dynamic>>> fetchPage(int from, int to);
  Future<Map<String, dynamic>?> fetchEntry(String id);
  Future<Map<String, dynamic>> insertEntry(Map<String, dynamic> values);
  Future<void> updateEntry(String id, Map<String, dynamic> values);
  Future<void> upsertFeedback(Map<String, dynamic> values);
  Future<void> deleteFeedback(String id);
  Future<void> deleteEntry(String id);
  Future<void> deleteEntries(String userId);
}

class SupabaseEntriesClientGateway implements SupabaseEntriesGateway {
  SupabaseEntriesClientGateway(this._client);
  final SupabaseClient _client;

  @override
  String? get userId => _client.auth.currentUser?.id;

  @override
  Future<List<Map<String, dynamic>>> fetchPage(int from, int to) => _client
      .from('entries')
      .select('*, ai_feedback(*)')
      .order('created_at', ascending: false)
      .order('id')
      .range(from, to);

  @override
  Future<Map<String, dynamic>?> fetchEntry(String id) => _client
      .from('entries')
      .select('*, ai_feedback(*)')
      .eq('id', id)
      .maybeSingle();

  @override
  Future<Map<String, dynamic>> insertEntry(Map<String, dynamic> values) =>
      _client.from('entries').insert(values).select().single();

  @override
  Future<void> updateEntry(String id, Map<String, dynamic> values) async {
    await _client.from('entries').update(values).eq('id', id);
  }

  @override
  Future<void> upsertFeedback(Map<String, dynamic> values) async {
    await _client.from('ai_feedback').upsert(values, onConflict: 'entry_id');
  }

  @override
  Future<void> deleteFeedback(String id) async {
    await _client.from('ai_feedback').delete().eq('entry_id', id);
  }

  @override
  Future<void> deleteEntry(String id) async {
    await _client.from('entries').delete().eq('id', id);
  }

  @override
  Future<void> deleteEntries(String userId) async {
    await _client.from('entries').delete().eq('user_id', userId);
  }
}

/// BACKEND_SPEC 5.2: RLS가 본인 행만 노출하며, 샘플·응답 캐시는 두지 않는다.
class SupabaseEntriesRepository implements EntriesRepository {
  SupabaseEntriesRepository(this._gateway);
  final SupabaseEntriesGateway _gateway;
  static const _pageSize = 1000;
  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static String? _utc(DateTime? value) => value?.toUtc().toIso8601String();
  static DateTime _local(String value) => DateTime.parse(value).toLocal();

  static Entry _fromRow(Map<String, dynamic> row) {
    final feedback = row['ai_feedback'] as Map<String, dynamic>?;
    final analyzedAt = row['analyzed_at'] as String?;
    return Entry(
      id: row['id'] as String,
      body: row['body'] as String,
      emotion: Emotion.values.byName(row['emotion'] as String),
      intensity: row['intensity'] as int,
      score: row['score'] as int,
      createdAt: _local(row['created_at'] as String),
      factors: List<String>.from(row['factors'] as List),
      analysisStatus: AnalysisStatus.values.byName(
        row['analysis_status'] as String,
      ),
      analysis: analyzedAt == null
          ? null
          : EntryAnalysis(
              keywords: List<String>.from(
                row['analysis_keywords'] as List? ?? [],
              ),
              analyzedAt: _local(analyzedAt),
              feedback: feedback == null
                  ? null
                  : AiFeedback(
                      comment: feedback['comment'] as String,
                      suggestions: List<String>.from(
                        feedback['suggestions'] as List,
                      ),
                      createdAt: _local(feedback['created_at'] as String),
                    ),
            ),
    );
  }

  @override
  Future<List<Entry>> list() async {
    final entries = <Entry>[];
    for (var from = 0; ; from += _pageSize) {
      final rows = await _gateway.fetchPage(from, from + _pageSize - 1);
      entries.addAll(rows.map(_fromRow));
      if (rows.length < _pageSize) return entries;
    }
  }

  @override
  Future<Entry?> get(String id) async {
    // 예전 로컬 알림의 e1000 같은 id는 서버 UUID 오류 대신 없는 기록으로 처리.
    if (!_uuid.hasMatch(id)) return null;
    final row = await _gateway.fetchEntry(id);
    return row == null ? null : _fromRow(row);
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
  }) async => _fromRow(
    await _gateway.insertEntry({
      'body': body,
      'emotion': emotion.name,
      'intensity': intensity,
      'score': score,
      'created_at': _utc(createdAt),
      'factors': factors,
      // 분석 결과를 같은 insert에 담아, 저장 직후 따로 고치는 요청을 없앤다.
      if (analysis != null) ...{
        'analysis_keywords': analysis.keywords,
        'analyzed_at': _utc(analysis.analyzedAt),
      },
    }),
  );

  @override
  Future<void> update(Entry entry) async {
    final feedback = entry.feedback;
    // 분석 상태보다 코멘트를 먼저 저장한다. 중간 실패는 호출자에게 전달한다.
    if (feedback != null) {
      await _gateway.upsertFeedback({
        'entry_id': entry.id,
        'comment': feedback.comment,
        'suggestions': feedback.suggestions,
        'created_at': _utc(feedback.createdAt),
      });
    }
    await _gateway.updateEntry(entry.id, {
      'body': entry.body,
      'emotion': entry.emotion.name,
      'intensity': entry.intensity,
      'score': entry.score,
      'created_at': _utc(entry.createdAt),
      'factors': entry.factors,
      'analysis_status': entry.analysisStatus.name,
      'analysis_keywords': entry.analysis?.keywords,
      'analyzed_at': _utc(entry.analysis?.analyzedAt),
    });
    if (feedback == null) await _gateway.deleteFeedback(entry.id);
  }

  @override
  Future<void> delete(String id) => _gateway.deleteEntry(id);

  @override
  Future<void> deleteAll() async {
    final userId = _gateway.userId;
    if (userId == null) throw StateError('기록 전체 삭제에는 로그인이 필요합니다.');
    await _gateway.deleteEntries(userId);
  }
}

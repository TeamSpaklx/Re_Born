import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionException, FunctionResponse, SupabaseClient;

import '../../../core/providers/clock_provider.dart';
import '../../entries/models/entry.dart';
import '../models/ai_feedback.dart';
import 'ai_comment_service.dart';

abstract interface class AiCommentFunctionGateway {
  Future<FunctionResponse> invoke(Map<String, dynamic> body);
}

class SupabaseAiCommentFunctionGateway implements AiCommentFunctionGateway {
  SupabaseAiCommentFunctionGateway(this._client);
  final SupabaseClient _client;

  @override
  Future<FunctionResponse> invoke(Map<String, dynamic> body) =>
      _client.functions.invoke('ai-comment', body: body);
}

/// 오류 응답 본문이나 일기 본문 대신 명세의 오류 코드만 보관한다.
class AiCommentFailure implements Exception {
  const AiCommentFailure(this.code, {this.status});
  final String code;
  final int? status;

  @override
  String toString() => 'AiCommentFailure($code)';
}

class SupabaseAiCommentService implements AiCommentService {
  SupabaseAiCommentService(
    this._gateway, {
    required this.clock,
    this.timeout = defaultTimeout,
  });

  static const defaultTimeout = Duration(seconds: 30);
  final AiCommentFunctionGateway _gateway;
  final Clock clock;
  final Duration timeout;

  static AiCommentFailure _failure(int status) =>
      AiCommentFailure(switch (status) {
        400 => 'invalid_input',
        401 => 'unauthorized',
        429 => 'rate_limited',
        504 => 'ai_timeout',
        _ => 'ai_failed',
      }, status: status);

  @override
  Future<AiFeedback> analyze(Entry entry, {required CommentTone tone}) async {
    final FunctionResponse response;
    try {
      response = await _gateway
          .invoke({
            'body': entry.body,
            'emotion': entry.emotion.name,
            'intensity': entry.intensity,
            'factors': entry.factors,
            'tone': tone.name,
          })
          .timeout(timeout);
    } on FunctionException catch (error) {
      throw _failure(error.status);
    } on TimeoutException {
      throw const AiCommentFailure('ai_timeout');
    }
    if (response.status != 200) throw _failure(response.status);
    final data = response.data;
    if (data is! Map) throw const AiCommentFailure('ai_failed');
    final comment = data['comment'];
    final suggestions = data['suggestions'];
    if (comment is! String ||
        comment.trim().isEmpty ||
        suggestions is! List ||
        suggestions.length > 10 ||
        suggestions.any(
          (s) => s is! String || s.trim().isEmpty || s.runes.length > 100,
        )) {
      throw const AiCommentFailure('ai_failed');
    }
    return AiFeedback(
      comment: comment.trim(),
      suggestions: List<String>.from(suggestions),
      createdAt: clock(),
    );
  }
}

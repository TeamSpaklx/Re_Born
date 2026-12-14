import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/guest_mode.dart';
import 'package:reborn_app/features/ai_comment/data/fake_ai_comment_service.dart';
import 'package:reborn_app/features/ai_comment/data/supabase_ai_comment_service.dart';
import 'package:reborn_app/features/ai_comment/models/ai_feedback.dart';
import 'package:reborn_app/features/analysis/analysis_service.dart';
import 'package:reborn_app/features/entries/data/in_memory_entries_repository.dart';
import 'package:reborn_app/features/entries/models/emotion.dart';
import 'package:reborn_app/features/entries/models/entry.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Gateway implements AiCommentFunctionGateway {
  Map<String, dynamic>? body;
  FunctionResponse response = FunctionResponse(
    status: 200,
    data: {
      'comment': '잠시 쉬어 가도 괜찮아요.',
      'suggestions': ['산책하기'],
    },
  );
  Object? error;
  Completer<FunctionResponse>? pending;

  @override
  Future<FunctionResponse> invoke(Map<String, dynamic> body) async {
    this.body = body;
    if (error case final e?) throw e;
    return pending == null ? response : pending!.future;
  }
}

void main() {
  final now = DateTime(2026, 12, 15, 9);
  final entry = Entry(
    id: 'entry',
    body: '친구와 다퉜다',
    emotion: Emotion.sadness,
    intensity: 4,
    score: -4,
    factors: const ['친구'],
    createdAt: now,
  );
  late _Gateway gateway;
  late SupabaseAiCommentService service;
  setUp(() {
    gateway = _Gateway();
    service = SupabaseAiCommentService(gateway, clock: () => now);
  });

  test('함수에 일기·감정·강도·요인·말투만 보내고 응답 시각을 붙인다', () async {
    final feedback = await service.analyze(entry, tone: CommentTone.plain);
    expect(gateway.body, {
      'body': entry.body,
      'emotion': 'sadness',
      'intensity': 4,
      'factors': ['친구'],
      'tone': 'plain',
    });
    expect(feedback.comment, '잠시 쉬어 가도 괜찮아요.');
    expect(feedback.suggestions, ['산책하기']);
    expect(feedback.createdAt, now);
    expect(service.timeout, const Duration(seconds: 30));
  });

  test('제안이 없는 정상 응답도 허용한다', () async {
    gateway.response = FunctionResponse(
      status: 200,
      data: {'comment': '쉬어 가세요.', 'suggestions': []},
    );
    expect(
      (await service.analyze(entry, tone: CommentTone.warm)).suggestions,
      isEmpty,
    );
  });

  for (final (status, code) in [
    (400, 'invalid_input'),
    (401, 'unauthorized'),
    (429, 'rate_limited'),
    (502, 'ai_failed'),
    (504, 'ai_timeout'),
  ]) {
    test('HTTP $status 응답과 SDK 예외를 $code로 처리한다', () async {
      gateway.response = FunctionResponse(
        status: status,
        data: 'not necessarily JSON',
      );
      final matcher = isA<AiCommentFailure>()
          .having((e) => e.code, 'code', code)
          .having((e) => e.status, 'status', status);
      await expectLater(
        service.analyze(entry, tone: CommentTone.warm),
        throwsA(matcher),
      );
      gateway.error = FunctionException(
        status: status,
        details: {
          'error': {'code': code},
        },
      );
      await expectLater(
        service.analyze(entry, tone: CommentTone.warm),
        throwsA(matcher),
      );
    });
  }

  test('잘못된 성공 응답과 제안 형식은 ai_failed로 처리한다', () async {
    for (final data in <Object?>[
      null,
      'text',
      {},
      {'comment': ' ', 'suggestions': []},
      {'comment': 'x', 'suggestions': 'not-list'},
      {
        'comment': 'x',
        'suggestions': [1],
      },
      {
        'comment': 'x',
        'suggestions': [''],
      },
      {'comment': 'x', 'suggestions': List.filled(11, 'x')},
      {
        'comment': 'x',
        'suggestions': ['x' * 101],
      },
    ]) {
      gateway.response = FunctionResponse(status: 200, data: data);
      await expectLater(
        service.analyze(entry, tone: CommentTone.warm),
        throwsA(
          isA<AiCommentFailure>().having((e) => e.code, 'code', 'ai_failed'),
        ),
      );
    }
  });

  testWidgets('30초 응답이 없으면 실패하고 늦은 응답으로 성공하지 않는다', (tester) async {
    gateway.pending = Completer<FunctionResponse>();
    final result = expectLater(
      service.analyze(entry, tone: CommentTone.warm),
      throwsA(
        isA<AiCommentFailure>().having((e) => e.code, 'code', 'ai_timeout'),
      ),
    );
    await tester.pump(const Duration(seconds: 30));
    await result;
    gateway.pending!.complete(gateway.response);
    await tester.pump();
  });

  test('네트워크 예외를 숨기지 않는다', () async {
    final error = StateError('offline');
    gateway.error = error;
    await expectLater(
      service.analyze(entry, tone: CommentTone.warm),
      throwsA(same(error)),
    );
  });

  test('함수 실패는 분석 상태를 failed로 남기고 일기를 보존한다', () async {
    final entries = InMemoryEntriesRepository(initial: [entry]);
    final analysis = AnalysisService(
      entries: entries,
      aiComment: service,
      clock: () => now,
    );
    gateway.response = FunctionResponse(
      status: 504,
      data: {
        'error': {'code': 'ai_timeout'},
      },
    );
    final failed = await analysis.requestFeedback(
      entry.id,
      tone: CommentTone.warm,
    );
    expect(failed.analysisStatus, AnalysisStatus.failed);
    expect((await entries.get(entry.id))!.body, entry.body);
    gateway.response = FunctionResponse(
      status: 200,
      data: {'comment': '쉬어 가세요.', 'suggestions': []},
    );
    final retried = await analysis.retryAnalysis(
      entry.id,
      tone: CommentTone.warm,
    );
    expect(retried.analysisStatus, AnalysisStatus.done);
    expect(retried.feedback!.comment, '쉬어 가세요.');
  });

  test('provider는 둘러보기·클라이언트 없는 테스트에 기존 가짜 서비스를 쓴다', () {
    final offline = ProviderContainer();
    addTearDown(offline.dispose);
    expect(offline.read(aiCommentServiceProvider), isA<FakeAiCommentService>());
    final client = SupabaseClient(
      'http://localhost:1',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);
    final c = ProviderContainer(
      overrides: [supabaseClientProvider.overrideWithValue(client)],
    );
    addTearDown(c.dispose);
    expect(c.read(aiCommentServiceProvider), isA<SupabaseAiCommentService>());
    c.read(guestModeProvider.notifier).set(true);
    expect(c.read(aiCommentServiceProvider), isA<FakeAiCommentService>());
  });
}

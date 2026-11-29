import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/app/theme/app_theme.dart';
import 'package:reborn_app/features/ai_comment/presentation/ai_comment_pending.dart';

void main() {
  testWidgets('기다리는 시간이 길어지면 문구가 바뀌고 15초 뒤엔 나가도 된다고 알린다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: AiCommentPending()),
      ),
    );
    String message() => tester
        .widget<Text>(find.byKey(const Key('ai-comment-pending-message')))
        .data!;

    expect(message(), '일기를 읽고 있어요…');
    await tester.pump(const Duration(seconds: 5));
    expect(message(), '코멘트를 정리하고 있어요…');
    await tester.pump(const Duration(seconds: 10));
    expect(message(), contains('닫아도 도착하면 알려 드릴게요'));
  });
}

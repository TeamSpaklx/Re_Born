import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/core/platform/notification_service.dart';

/// AI 코멘트 기기 알림의 id·payload 규칙 (SPEC F-10).
void main() {
  test('payload는 entry:<id>이고 되돌릴 수 있다', () {
    expect(aiCommentPayload('e1'), 'entry:e1');
    expect(entryIdFromPayload('entry:e1'), 'e1');
    expect(entryIdFromPayload('entry:'), isNull);
    expect(entryIdFromPayload('reminder'), isNull);
    expect(entryIdFromPayload(null), isNull);
  });

  test('같은 일기는 같은 알림 id(다시 오면 바뀜), 리마인드·테스트 id와 안 겹친다', () {
    expect(aiCommentNotificationId('e1'), aiCommentNotificationId('e1'));
    for (final id in ['e1', 'abc', '']) {
      expect(aiCommentNotificationId(id), inInclusiveRange(1000, 0x7fffffff));
    }
  });

  test('알림 id는 실행마다 같은 값이다(FNV-1a, String.hashCode에 기대지 않음)', () {
    expect(aiCommentNotificationId(''), 1000 + (0x811c9dc5 & 0x3fffffff));
  });

  test('일기 1만 개의 알림 id가 서로 겹치지 않는다', () {
    final ids = {
      for (var i = 0; i < 10000; i++) aiCommentNotificationId('entry-$i'),
    };
    expect(ids.length, 10000);
  });

  test('dispose하면 알림 탭 스트림이 닫힌다', () async {
    final service = LocalNotificationService();
    final done = service.openedEntryIds.toList();
    service.dispose();
    expect(await done, isEmpty);
  });
}

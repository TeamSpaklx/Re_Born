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
      expect(
        aiCommentNotificationId(id),
        inInclusiveRange(1000, 1000 + 0x7fff),
      );
    }
  });
}

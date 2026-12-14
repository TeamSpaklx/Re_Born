import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/home/models/greeting_pool.dart';

void main() {
  test('닉네임이 있으면 "닉네임님, "으로 시작한다', () {
    expect(GreetingPool.format(5, '규리'), '규리님, 오늘은 누구와\n마음을 나눴나요?');
  });

  test('닉네임이 비어 있으면(둘러보기) "님, " 없이 문장만 보여 준다', () {
    expect(GreetingPool.format(5, ''), '오늘은 누구와\n마음을 나눴나요?');
    expect(GreetingPool.format(0, '  '), '오늘도 즐거운\n하루 보내세요!');
    for (var i = 0; i < GreetingPool.messages.length; i++) {
      final text = GreetingPool.format(i, '');
      expect(text, isNot(contains('님')));
      expect(text, isNot(startsWith(',')));
      expect(text, isNot(startsWith(' ')));
    }
  });
}

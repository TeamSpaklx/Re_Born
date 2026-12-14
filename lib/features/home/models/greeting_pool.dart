import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 홈 인사말 문구 풀. `{n}`은 닉네임으로 바뀌고, 닉네임이 없으면 `{n}님, `을 뺀다. 줄바꿈 위치는 디자인(두 줄)에 맞춘다.
/// 문구는 Figma에 없어 정한 임시값이다(팀 확인 필요).
abstract final class GreetingPool {
  static const messages = [
    '{n}님, 오늘도 즐거운\n하루 보내세요!',
    '{n}님, 오늘 마음은\n어떤가요?',
    '{n}님, 반가워요!\n오늘도 천천히 기록해 봐요.',
    '{n}님, 오늘 하루도\n수고 많았어요.',
    '{n}님, 작은 마음도\n소중하게 남겨 봐요.',
    '{n}님, 오늘은 누구와\n마음을 나눴나요?',
    '{n}님, 오늘의 마음을\n한 줄로 남겨 볼까요?',
    '{n}님, 오늘도 잘 왔어요.\n편하게 시작해 봐요.',
  ];

  /// 닉네임이 비어 있으면(둘러보기) "님, " 없이 문장만 보여 준다.
  static String format(int index, String nickname) {
    final message = messages[index % messages.length];
    final name = nickname.trim();
    if (name.isEmpty) return message.replaceFirst('{n}님, ', '');
    return message.replaceAll('{n}', name);
  }
}

/// 앱을 켤 때 뽑는 첫 인사말 번호. 이후 새로고침은 HomeGreeting이 다른 문구를 고른다.
final greetingIndexProvider = Provider<int>(
  (ref) => Random().nextInt(GreetingPool.messages.length),
);

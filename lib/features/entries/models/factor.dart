import 'package:flutter/widgets.dart' show StringCharacters;

/// 영향 요인: "무엇 때문에 이런 마음이었는지" (SPEC F-03). 일기에는 [label]만 저장한다.
/// 기본 요인([presets]) 뒤에 사용자가 직접 만든 요인이 붙는다. 직접 만든 요인은 아이콘(이모지)을
/// [iconChoices]에서 고르거나 직접 넣을 수 있고, 고르지 않으면 ✏️다.
class Factor {
  const Factor(this.emoji, this.label);

  /// 사용자가 직접 만든 요인.
  const Factor.custom(this.label, {this.emoji = customEmoji});

  final String emoji;
  final String label;

  static const customEmoji = '✏️';

  /// 한 일기에 고를 수 있는 요인 수.
  static const minPerEntry = 1;
  static const maxPerEntry = 5;

  /// 직접 만드는 요인 이름 글자 수.
  static const maxLabelLength = 10;

  static const presets = [
    Factor('📚', '공부'),
    Factor('🏫', '학교'),
    Factor('💼', '일'),
    Factor('🧑‍🤝‍🧑', '친구'),
    Factor('🏠', '가족'),
    Factor('💞', '연인'),
    Factor('🐾', '반려동물'),
    Factor('🏃', '운동'),
    Factor('😴', '잠'),
    Factor('🍚', '음식'),
    Factor('🌤️', '날씨'),
    Factor('💰', '돈'),
    Factor('🌿', '건강'),
    Factor('🎨', '취미'),
    Factor('🎮', '게임'),
    Factor('📱', 'SNS'),
    Factor('✈️', '여행'),
    Factor('🛋️', '휴식'),
  ];

  /// 직접 만드는 요인의 아이콘 고르기 격자. 첫 칸 ✏️가 기본값이고, 기본 요인의 이모지와 겹치지 않는다.
  static const iconChoices = [
    '✏️', '🎵', '🎸', '🎤', '📖', '🧩', '⚽', '🏀', //
    '🎯', '🍰', '☕', '🍜', '🍺', '🌧️', '🌙', '🔥', //
    '💤', '🧘', '🎬', '📷', '🛍️', '🚗', '🏥', '💊', //
    '🐱', '🐶', '🌸', '🎁', '💌', '🙏', '😭', '😡', //
  ];

  // `unicode: true`의 \p{…} 속성은 Dart에서 동작하지만 린트(valid_regexps)는 이를 모른다.
  static final _emojiPattern = RegExp(
    // ignore: valid_regexps
    r'\p{Extended_Pictographic}|\p{Regional_Indicator}',
    unicode: true,
  );

  /// 직접 넣은 아이콘 검사: 이모지 한 개(국기·피부색·합친 이모지 포함)만 된다. 문제가 없으면 null.
  static String? validateEmoji(String input) {
    final trimmed = input.trim();
    if (trimmed.characters.length != 1 || !_emojiPattern.hasMatch(trimmed)) {
      return '이모지 하나만 넣어 주세요.';
    }
    return null;
  }

  /// 이름으로 요인을 찾는다. 기본 → 직접 만든 것 순, 없으면(지운 요인) 직접 만든 요인 모양.
  static Factor resolve(String label, [List<Factor> custom = const []]) {
    for (final f in presets) {
      if (f.label == label) return f;
    }
    for (final f in custom) {
      if (f.label == label) return f;
    }
    return Factor.custom(label);
  }

  /// 직접 만들 요인 이름 검사. 문제가 없으면 null.
  /// [editing]은 고치는 중인 요인의 지금 이름으로, 그 이름은 "이미 있는 요인"으로 치지 않는다.
  static String? validateLabel(
    String label,
    List<Factor> existing, {
    String? editing,
  }) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return '이름을 입력해 주세요.';
    if (trimmed.runes.length > maxLabelLength) {
      return '이름은 $maxLabelLength자 이내로 입력해 주세요.';
    }
    if (trimmed != editing &&
        [...presets, ...existing].any((f) => f.label == trimmed)) {
      return '이미 있는 요인이에요.';
    }
    return null;
  }

  @override
  bool operator ==(Object other) => other is Factor && other.label == label;

  @override
  int get hashCode => label.hashCode;
}

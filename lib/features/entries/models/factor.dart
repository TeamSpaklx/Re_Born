/// 영향 요인: "무엇 때문에 이런 마음이었는지" (SPEC F-03). 일기에는 [label]만 저장한다.
/// 기본 요인([presets]) 뒤에 사용자가 직접 만든 요인(이모지 ✏️)이 붙는다.
class Factor {
  const Factor(this.emoji, this.label);

  /// 사용자가 직접 만든 요인.
  const Factor.custom(this.label) : emoji = customEmoji;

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
  static String? validateLabel(String label, List<Factor> existing) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return '이름을 입력해 주세요.';
    if (trimmed.runes.length > maxLabelLength) {
      return '이름은 $maxLabelLength자 이내로 입력해 주세요.';
    }
    if ([...presets, ...existing].any((f) => f.label == trimmed)) {
      return '이미 있는 요인이에요.';
    }
    return null;
  }

  @override
  bool operator ==(Object other) => other is Factor && other.label == label;

  @override
  int get hashCode => label.hashCode;
}

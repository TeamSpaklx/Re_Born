import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/entries/models/entry_validator.dart';
import 'package:reborn_app/features/entries/models/factor.dart';

void main() {
  test('기본 요인 이름은 겹치지 않는다', () {
    final labels = Factor.presets.map((f) => f.label).toSet();
    expect(labels.length, Factor.presets.length);
  });

  test('요인은 1~5개여야 한다', () {
    expect(EntryValidator.validateFactors([]), isNotNull);
    expect(EntryValidator.validateFactors(['공부']), isNull);
    expect(EntryValidator.validateFactors(['a', 'b', 'c', 'd', 'e']), isNull);
    expect(
      EntryValidator.validateFactors(['a', 'b', 'c', 'd', 'e', 'f']),
      isNotNull,
    );
  });

  test('직접 만드는 이름: 빈 이름·10자 초과·이미 있는 이름은 안 된다', () {
    expect(Factor.validateLabel('  ', const []), isNotNull);
    expect(Factor.validateLabel('가' * 11, const []), isNotNull);
    expect(Factor.validateLabel('공부', const []), isNotNull);
    expect(
      Factor.validateLabel('동아리', const [Factor.custom('동아리')]),
      isNotNull,
    );
    expect(Factor.validateLabel(' 동아리 ', const []), isNull);
  });

  test('이름으로 찾기: 기본 → 직접 만든 것, 지운 요인은 ✏️ 모양', () {
    expect(Factor.resolve('공부').emoji, '📚');
    expect(
      Factor.resolve('동아리', const [Factor.custom('동아리')]).emoji,
      Factor.customEmoji,
    );
    expect(Factor.resolve('없는요인').label, '없는요인');
  });

  test('직접 넣는 아이콘: 이모지 한 개만 된다', () {
    for (final ok in ['😀', '🇰🇷', '👍🏽', '🧑‍🤝‍🧑', '✏️', ' 🎵 ']) {
      expect(Factor.validateEmoji(ok), isNull, reason: ok);
    }
    for (final bad in ['', 'a', '가', '1', '😀😀', '🎵a']) {
      expect(Factor.validateEmoji(bad), isNotNull, reason: bad);
    }
  });

  test('아이콘 격자: ✏️가 처음이고, 겹치지 않고, 모두 이모지 하나다', () {
    expect(Factor.iconChoices.first, Factor.customEmoji);
    expect(Factor.iconChoices.toSet().length, Factor.iconChoices.length);
    for (final e in Factor.iconChoices) {
      expect(Factor.validateEmoji(e), isNull, reason: e);
    }
  });

  test('이름 고치기: 자기 지금 이름은 중복으로 치지 않는다', () {
    const existing = [Factor.custom('동아리'), Factor.custom('밴드')];
    expect(Factor.validateLabel('동아리', existing, editing: '동아리'), isNull);
    expect(Factor.validateLabel('밴드', existing, editing: '동아리'), isNotNull);
  });

  test('직접 만든 요인은 고른 아이콘으로 찾아진다', () {
    expect(
      Factor.resolve('동아리', const [Factor.custom('동아리', emoji: '🎵')]).emoji,
      '🎵',
    );
  });
}

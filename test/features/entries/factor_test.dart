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
}

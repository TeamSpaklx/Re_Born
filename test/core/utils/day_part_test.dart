import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/core/utils/day_part.dart';

void main() {
  DateTime at(int h, int m) => DateTime(2026, 11, 29, h, m);

  test('시간대 경계: 아침 5~11, 점심 11~17, 저녁 17~21, 밤 21~5', () {
    expect(dayPartOf(at(4, 59)), DayPart.night);
    expect(dayPartOf(at(5, 0)), DayPart.morning);
    expect(dayPartOf(at(10, 59)), DayPart.morning);
    expect(dayPartOf(at(11, 0)), DayPart.noon);
    expect(dayPartOf(at(16, 59)), DayPart.noon);
    expect(dayPartOf(at(17, 0)), DayPart.evening);
    expect(dayPartOf(at(20, 59)), DayPart.evening);
    expect(dayPartOf(at(21, 0)), DayPart.night);
    expect(dayPartOf(at(0, 0)), DayPart.night);
  });

  test('대표 시각은 그 시간대 안에 있다', () {
    for (final part in DayPart.values) {
      expect(dayPartOf(part.on(DateTime(2026, 11, 29))), part);
    }
  });
}

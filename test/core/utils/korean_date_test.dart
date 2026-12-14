import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/core/utils/korean_date.dart';

void main() {
  test('월 일 요일 형태로 만든다', () {
    expect(formatKoreanDate(DateTime(2018, 9, 13)), '9월 13일 목요일');
    expect(formatKoreanDate(DateTime(2026, 10, 19)), '10월 19일 월요일');
    expect(formatKoreanDate(DateTime(2026, 1, 4)), '1월 4일 일요일');
  });

  test('formatKoreanHour: 정각은 "오후 1시", 아니면 "오전 9시 30분"', () {
    expect(formatKoreanHour(DateTime(2026, 1, 1, 13)), '오후 1시');
    expect(formatKoreanHour(DateTime(2026, 1, 1, 9, 30)), '오전 9시 30분');
    expect(formatKoreanHour(DateTime(2026, 1, 1, 0, 5)), '오전 12시 5분');
    expect(formatKoreanHour(DateTime(2026, 1, 1, 12)), '오후 12시');
  });
}

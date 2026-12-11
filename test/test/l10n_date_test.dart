import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/utils/text_utils.dart';

void main() {
  group('formatClockTime', () {
    test('uses Western digits and Arabic meridiem labels', () {
      expect(formatClockTime(DateTime(2026, 12, 11, 5, 1), arabic: true), '5:01 ص');
      expect(formatClockTime(DateTime(2026, 12, 11, 17, 1), arabic: true), '5:01 م');
    });

    test('uses AM/PM and a 12-hour clock in English', () {
      expect(formatClockTime(DateTime(2026, 12, 11, 5, 1), arabic: false), '5:01 AM');
      expect(formatClockTime(DateTime(2026, 12, 11, 17, 1), arabic: false), '5:01 PM');
    });

    test('handles noon and midnight', () {
      expect(formatClockTime(DateTime(2026, 12, 11, 0, 0), arabic: false), '12:00 AM');
      expect(formatClockTime(DateTime(2026, 12, 11, 12, 0), arabic: false), '12:00 PM');
      expect(formatClockTime(DateTime(2026, 12, 11, 0, 0), arabic: true), '12:00 ص');
      expect(formatClockTime(DateTime(2026, 12, 11, 12, 0), arabic: true), '12:00 م');
    });
  });
}

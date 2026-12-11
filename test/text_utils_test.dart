import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/utils/text_utils.dart';

void main() {
  group('normalizeForSearch', () {
    test('ignores alef variants', () {
      expect(normalizeForSearch('أحمد'), normalizeForSearch('احمد'));
      expect(normalizeForSearch('إبراهيم'), normalizeForSearch('ابراهيم'));
      expect(normalizeForSearch('آمنة'), normalizeForSearch('امنه'));
    });

    test('ignores diacritics and tatweel', () {
      expect(normalizeForSearch('مُحَمَّد'), 'محمد');
      expect(normalizeForSearch('مـــحمد'), 'محمد');
    });

    test('treats ta marbuta and ha the same', () {
      expect(normalizeForSearch('ملاحظة'), normalizeForSearch('ملاحظه'));
    });

    test('treats alef maqsura and ya the same', () {
      expect(normalizeForSearch('على'), normalizeForSearch('علي'));
    });

    test('lowercases latin text and collapses whitespace', () {
      expect(normalizeForSearch('  Voice   NOTES '), 'voice notes');
    });
  });

  group('detectDirection', () {
    test('arabic text is right to left', () {
      expect(detectDirection('ملاحظة جديدة'), TextDirection.rtl);
    });

    test('english text is left to right', () {
      expect(detectDirection('shopping list'), TextDirection.ltr);
    });

    test('first strong character wins', () {
      expect(detectDirection('123 456 أحمد'), TextDirection.rtl);
      expect(detectDirection('123 456 Ahmed'), TextDirection.ltr);
    });

    test('digits alone fall back', () {
      expect(
        detectDirection('1234', fallback: TextDirection.rtl),
        TextDirection.rtl,
      );
    });
  });

  group('formatStamp', () {
    final now = DateTime(2026, 12, 7, 18, 30);

    test('today shows the time', () {
      expect(formatStamp(DateTime(2026, 12, 7, 9, 5), now: now), '9:05 AM');
    });

    test('yesterday is named', () {
      expect(formatStamp(DateTime(2026, 12, 6, 22), now: now), 'Yesterday');
    });

    test('same year shows day and month', () {
      expect(formatStamp(DateTime(2026, 3, 2), now: now), '2 Mar');
    });

    test('other years include the year', () {
      expect(formatStamp(DateTime(2024, 3, 2), now: now), '2 Mar 2024');
    });
  });

  test('word count handles arabic and empty text', () {
    expect(wordCountLabel(''), '');
    expect(wordCountLabel('one'), '1 word');
    expect(wordCountLabel('ملاحظة واحدة'), '2 words');
  });
}

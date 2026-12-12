import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';

/// The search, the direction of a line and the stamps on a row are all plain
/// functions. They are pinned here so a refactor cannot quietly change what a
/// note looks like or what a search finds.
void main() {
  group('normalizeForSearch', () {
    test('folds the letter variants people type interchangeably', () {
      expect(normalizeForSearch('أحمد'), 'احمد');
      expect(normalizeForSearch('إسلام'), 'اسلام');
      expect(normalizeForSearch('آية'), 'ايه');
      expect(normalizeForSearch('ٱلله'), 'الله');
      expect(normalizeForSearch('مصطفى'), 'مصطفي');
      expect(normalizeForSearch('مدرسة'), 'مدرسه');
      expect(normalizeForSearch('مسؤول'), 'مسوول');
      expect(normalizeForSearch('شاطئ'), 'شاطي');
    });

    test('drops tashkeel and tatweel', () {
      expect(normalizeForSearch('كِتَاب'), 'كتاب');
      expect(normalizeForSearch('مـــرحبا'), 'مرحبا');
    });

    test('drops bidi marks and zero width characters', () {
      expect(normalizeForSearch('سلا\u200Fم'), 'سلام');
      expect(normalizeForSearch('\uFEFFحي'), 'حي');
    });

    test('lowercases and collapses spaces', () {
      expect(normalizeForSearch('  Hello   World  '), 'hello world');
      expect(normalizeForSearch('a\n\tb'), 'a b');
      expect(normalizeForSearch(''), '');
    });
  });

  group('detectDirection', () {
    test('reads the first strong character', () {
      expect(detectDirection('مرحبا'), TextDirection.rtl);
      expect(detectDirection('Hello'), TextDirection.ltr);
      expect(detectDirection('123 مرحبا'), TextDirection.rtl);
      expect(detectDirection('123 Hello'), TextDirection.ltr);
    });

    test('falls back when there is no letter at all', () {
      expect(detectDirection('123 !!!'), TextDirection.ltr);
      expect(
        detectDirection('', fallback: TextDirection.rtl),
        TextDirection.rtl,
      );
      expect(
        detectDirection('42', fallback: TextDirection.rtl),
        TextDirection.rtl,
      );
    });
  });

  group('formatClockTime', () {
    test('is a fixed 12-hour clock', () {
      expect(
        formatClockTime(DateTime(2026, 1, 1, 0, 5), arabic: false),
        '12:05 AM',
      );
      expect(
        formatClockTime(DateTime(2026, 1, 1, 12, 0), arabic: false),
        '12:00 PM',
      );
      expect(
        formatClockTime(DateTime(2026, 1, 1, 13, 5), arabic: false),
        '1:05 PM',
      );
      expect(
        formatClockTime(DateTime(2026, 1, 1, 23, 59), arabic: false),
        '11:59 PM',
      );
      expect(
        formatClockTime(DateTime(2026, 1, 1, 13, 5), arabic: true),
        '1:05 م',
      );
      expect(
        formatClockTime(DateTime(2026, 1, 1, 9, 0), arabic: true),
        '9:00 ص',
      );
    });
  });

  group('firstLine', () {
    test('takes the first line and trims it', () {
      expect(firstLine('  hello  \nsecond'), 'hello');
      expect(firstLine('\n\nx'), 'x');
      expect(firstLine('   '), '');
    });

    test('shortens a long line with an ellipsis', () {
      final long = firstLine('a' * 70);
      expect(long.endsWith('…'), isTrue);
      expect(long.length, 61);
      expect(firstLine('a' * 60), 'a' * 60);
    });
  });

  group('formatStamp', () {
    final now = DateTime(2026, 3, 10, 9, 0);
    test('time today, Yesterday yesterday, then a date', () {
      expect(formatStamp(DateTime(2026, 3, 10, 8, 30), now: now), '8:30 AM');
      expect(formatStamp(DateTime(2026, 3, 9, 23, 0), now: now), 'Yesterday');
      expect(formatStamp(DateTime(2026, 3, 5), now: now), '5 Mar');
      expect(formatStamp(DateTime(2025, 12, 31), now: now), '31 Dec 2025');
    });
  });

  group('labels', () {
    test('counts notes', () {
      expect(countLabel(0), 'No notes');
      expect(countLabel(1), '1 note');
      expect(countLabel(5), '5 notes');
    });

    test('counts words', () {
      expect(wordCountLabel(''), '');
      expect(wordCountLabel('   '), '');
      expect(wordCountLabel('one'), '1 word');
      expect(wordCountLabel('a b  c'), '3 words');
    });
  });
}

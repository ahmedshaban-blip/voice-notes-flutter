import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/core/utils/transcript.dart';

void main() {
  group('insertTranscript', () {
    test('appends at the caret with a separating space', () {
      const value = TextEditingValue(
        text: 'call mum',
        selection: TextSelection.collapsed(offset: 8),
      );
      final result = insertTranscript(value, ' tomorrow');
      expect(result.text, 'call mum tomorrow');
      expect(result.selection.baseOffset, 'call mum tomorrow'.length);
    });

    test('inserts in the middle of a sentence', () {
      const value = TextEditingValue(
        text: 'buy bread and milk',
        selection: TextSelection.collapsed(offset: 9),
      );
      final result = insertTranscript(value, 'fresh');
      expect(result.text, 'buy bread fresh and milk');
    });

    test('does not double spaces', () {
      const value = TextEditingValue(
        text: 'already spaced ',
        selection: TextSelection.collapsed(offset: 15),
      );
      final result = insertTranscript(value, 'fine');
      expect(result.text, 'already spaced fine');
    });

    test('replaces a selection', () {
      const value = TextEditingValue(
        text: 'hello wrong world',
        selection: TextSelection(baseOffset: 6, extentOffset: 11),
      );
      final result = insertTranscript(value, 'right');
      expect(result.text, 'hello right world');
    });

    test('keeps arabic text intact', () {
      const value = TextEditingValue(
        text: 'روح',
        selection: TextSelection.collapsed(offset: 3),
      );
      final result = insertTranscript(value, 'النهاردة');
      expect(result.text, 'روح النهاردة');
    });

    test('ignores empty speech', () {
      const value = TextEditingValue(
        text: 'unchanged',
        selection: TextSelection.collapsed(offset: 0),
      );
      expect(insertTranscript(value, '   ').text, 'unchanged');
    });

    test('appends at the end when there is no valid selection', () {
      const value = TextEditingValue(text: 'start');
      final result = insertTranscript(value, 'end');
      expect(result.text, 'start end');
    });
  });

  group('isSameSegment', () {
    test('a growing guess is the same segment', () {
      expect(isSameSegment('اشتري خبز ولبن', 'اشتري خبز'), isTrue);
    });

    test('a shortened guess is the same segment', () {
      expect(isSameSegment('اشتري', 'اشتري خبز'), isTrue);
    });

    test('a phrase started over is a new segment', () {
      expect(isSameSegment('الجزء التاني', 'الجزء الأول'), isFalse);
    });
  });

  group('writeSegment', () {
    test(
      'a growing guess replaces the previous words instead of repeating them',
      () {
        const empty = TextEditingValue(
          text: 'قائمة',
          selection: TextSelection.collapsed(offset: 5),
        );
        final first = writeSegment(empty, words: 'واحد', replace: false);
        expect(first.value.text, 'قائمة واحد');

        final second = writeSegment(
          first.value,
          words: 'واحد اتنين',
          start: first.start,
          previous: first.inserted,
          replace: true,
        );
        expect(second.value.text, 'قائمة واحد اتنين');
      },
    );

    test('a new phrase is inserted after the previous one', () {
      const empty = TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
      final first = writeSegment(empty, words: 'الجزء الأول', replace: false);
      final second = writeSegment(
        first.value,
        words: 'الجزء التاني',
        start: first.start,
        previous: first.inserted,
        replace: false,
      );
      expect(second.value.text, 'الجزء الأول الجزء التاني');
    });

    test('replacing keeps the words after the segment in place', () {
      const value = TextEditingValue(
        text: 'قبل كلام بعد',
        selection: TextSelection.collapsed(offset: 8),
      );
      final write = writeSegment(
        value,
        words: 'كلام جديد',
        start: 4,
        previous: 'كلام',
        replace: true,
      );
      expect(write.value.text, 'قبل كلام جديد بعد');
    });

    test('replacement is skipped when the note changed under it', () {
      const value = TextEditingValue(
        text: 'كتبت حاجة بنفسي',
        selection: TextSelection.collapsed(offset: 16),
      );
      final write = writeSegment(
        value,
        words: 'كلام',
        start: 0,
        previous: 'قديم',
        replace: true,
      );
      expect(write.value.text, contains('كلام'));
      expect(write.value.text, contains('كتبت حاجة بنفسي'));
    });
  });
}

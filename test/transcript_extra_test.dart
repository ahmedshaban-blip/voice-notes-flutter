import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/core/utils/transcript.dart';

/// Dictation writes a growing guess into the note. Every way that guess can
/// arrive is pinned here: the words the user already saw must stay, and a
/// revised guess must replace itself instead of piling up.
void main() {
  TextEditingValue at(String text, int caret) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: caret),
  );

  group('insertTranscript', () {
    test('appends at the caret with one separating space', () {
      final out = insertTranscript(at('hello', 5), 'world');
      expect(out.text, 'hello world');
      expect(out.selection.baseOffset, 11);
    });

    test('does not double a space that is already there', () {
      expect(insertTranscript(at('hello ', 6), 'world').text, 'hello world');
    });

    test('keeps the text after the caret', () {
      expect(insertTranscript(at('ab', 1), 'X').text, 'a X b');
    });

    test('ignores empty words', () {
      expect(insertTranscript(at('hello', 5), '   ').text, 'hello');
    });

    test('appends when the selection is not valid', () {
      final value = const TextEditingValue(text: 'hello');
      expect(insertTranscript(value, 'world').text, 'hello world');
    });
  });

  group('isSameSegment', () {
    test('a guess that grows or is trimmed is the same segment', () {
      expect(isSameSegment('hello world', 'hello'), isTrue);
      expect(isSameSegment('hello', 'hello world'), isTrue);
      expect(isSameSegment('hello', 'hello'), isTrue);
    });

    test('a phrase started over is a new segment', () {
      expect(isSameSegment('goodbye', 'hello'), isFalse);
    });

    test('an empty side is always the same segment', () {
      expect(isSameSegment('', 'hello'), isTrue);
      expect(isSameSegment('hello', ''), isTrue);
    });
  });

  group('writeSegment', () {
    test('replaces the previous guess in place', () {
      final out = writeSegment(
        at('hello', 5),
        words: 'hello world',
        start: 0,
        previous: 'hello',
        replace: true,
      );
      expect(out.value.text, 'hello world');
      expect(out.start, 0);
      expect(out.inserted, 'hello world');
    });

    test('keeps the text around the segment', () {
      final out = writeSegment(
        at('before hello after', 12),
        words: 'goodbye',
        start: 7,
        previous: 'hello',
        replace: true,
      );
      expect(out.value.text, 'before goodbye after');
    });

    test(
      'inserts when the text at the start is no longer what was written',
      () {
        final out = writeSegment(
          at('typed', 5),
          words: 'hello',
          start: 0,
          previous: 'gone',
          replace: true,
        );
        expect(out.value.text, 'typed hello');
      },
    );

    test('inserts when not replacing', () {
      final out = writeSegment(
        at('', 0),
        words: 'hello',
        start: null,
        previous: '',
        replace: false,
      );
      expect(out.value.text, 'hello');
      expect(out.start, 0);
      expect(out.inserted, 'hello');
    });

    test('empty words leave the value alone', () {
      final value = at('hello', 5);
      final out = writeSegment(
        value,
        words: '  ',
        start: 2,
        previous: 'll',
        replace: true,
      );
      expect(out.value.text, 'hello');
      expect(out.start, 2);
      expect(out.inserted, 'll');
    });

    test('a start past the end of the text falls back to inserting', () {
      final out = writeSegment(
        at('ab', 2),
        words: 'c',
        start: 10,
        previous: 'zz',
        replace: true,
      );
      expect(out.value.text, 'ab c');
    });
  });
}

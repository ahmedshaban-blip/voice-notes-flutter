import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/utils/transcript.dart';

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
}

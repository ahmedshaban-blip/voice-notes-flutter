import 'package:flutter/services.dart';

final RegExp _endsWithSpace = RegExp(r'[\s\n]$');
final RegExp _startsWithSpace = RegExp(r'^[\s\n]');

/// One dictation segment as it currently sits in the note.
class SegmentWrite {
  const SegmentWrite(this.value, this.start, this.inserted);

  /// The note after the words were written into it.
  final TextEditingValue value;

  /// Where the segment begins in [value].
  final int start;

  /// Exactly what occupies the note from [start] onwards. The next hypothesis
  /// replaces this text instead of appending a second copy.
  final String inserted;
}

/// Whether [words] continues the segment [previous] rather than starting a new
/// one. The recogniser both grows its guess and revises it, and both are the
/// same segment; a phrase it starts over is not.
bool isSameSegment(String words, String previous) {
  if (words.isEmpty || previous.isEmpty) return true;
  return words.startsWith(previous) || previous.startsWith(words);
}

/// Writes the words the recogniser currently believes into [value].
///
/// When [replace] is true and the text at [start] is still exactly [previous],
/// that text is swapped for [words], so a growing or corrected guess updates in
/// place. Otherwise [words] is inserted at the caret as a new segment, which is
/// what happens when the recogniser starts a phrase over. Either way the words
/// the user has already seen end up in the note.
SegmentWrite writeSegment(
  TextEditingValue value, {
  required String words,
  int? start,
  String previous = '',
  required bool replace,
}) {
  final spoken = words.trim();
  if (spoken.isEmpty) {
    return SegmentWrite(value, start ?? value.text.length, previous);
  }

  final canReplace =
      replace &&
      start != null &&
      previous.isNotEmpty &&
      start >= 0 &&
      start + previous.length <= value.text.length &&
      value.text.substring(start, start + previous.length) == previous;

  if (!canReplace) {
    final next = insertTranscript(value, spoken);
    if (next.text == value.text) {
      return SegmentWrite(value, start ?? value.text.length, previous);
    }
    final begin = _commonPrefixLength(value.text, next.text);
    final inserted = next.text.substring(
      begin,
      next.text.length - _commonSuffixLength(value.text, next.text, begin),
    );
    return SegmentWrite(next, begin, inserted);
  }

  final base = value.text.replaceRange(start, start + previous.length, '');
  final before = base.substring(0, start);
  final after = base.substring(start);
  final needsLeadingSpace =
      before.isNotEmpty && !_endsWithSpace.hasMatch(before);
  final needsTrailingSpace =
      after.isNotEmpty && !_startsWithSpace.hasMatch(after);
  final inserted =
      '${needsLeadingSpace ? ' ' : ''}$spoken${needsTrailingSpace ? ' ' : ''}';

  return SegmentWrite(
    TextEditingValue(
      text: '$before$inserted$after',
      selection: TextSelection.collapsed(
        offset: before.length + inserted.length,
      ),
    ),
    start,
    inserted,
  );
}

int _commonPrefixLength(String a, String b) {
  final limit = a.length < b.length ? a.length : b.length;
  var index = 0;
  while (index < limit && a[index] == b[index]) {
    index++;
  }
  return index;
}

int _commonSuffixLength(String a, String b, int fromStart) {
  var suffix = 0;
  while (suffix < a.length - fromStart &&
      suffix < b.length - fromStart &&
      a[a.length - 1 - suffix] == b[b.length - 1 - suffix]) {
    suffix++;
  }
  return suffix;
}

/// Inserts recognised speech at the caret, keeping words separated from the
/// text already there. Returns the new value with the caret after the inserted
/// words, so a second utterance lands right after the first.
TextEditingValue insertTranscript(TextEditingValue value, String transcript) {
  final spoken = transcript.trim();
  if (spoken.isEmpty) return value;

  final length = value.text.length;
  final selection = value.selection;
  final start = selection.isValid ? selection.start.clamp(0, length) : length;
  final end = selection.isValid ? selection.end.clamp(start, length) : length;

  final before = value.text.substring(0, start);
  final after = value.text.substring(end);

  final needsLeadingSpace =
      before.isNotEmpty && !_endsWithSpace.hasMatch(before);
  final needsTrailingSpace =
      after.isNotEmpty && !_startsWithSpace.hasMatch(after);
  final insertion =
      '${needsLeadingSpace ? ' ' : ''}$spoken${needsTrailingSpace ? ' ' : ''}';

  return TextEditingValue(
    text: '$before$insertion$after',
    selection: TextSelection.collapsed(
      offset: before.length + insertion.length,
    ),
  );
}

import 'package:flutter/services.dart';

final RegExp _endsWithSpace = RegExp(r'[\s\n]$');
final RegExp _startsWithSpace = RegExp(r'^[\s\n]');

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

  final needsLeadingSpace = before.isNotEmpty && !_endsWithSpace.hasMatch(before);
  final needsTrailingSpace = after.isNotEmpty && !_startsWithSpace.hasMatch(after);
  final insertion = '${needsLeadingSpace ? ' ' : ''}$spoken${needsTrailingSpace ? ' ' : ''}';

  return TextEditingValue(
    text: '$before$insertion$after',
    selection: TextSelection.collapsed(offset: before.length + insertion.length),
  );
}

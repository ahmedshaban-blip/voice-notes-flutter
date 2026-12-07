import 'package:flutter/services.dart';

final RegExp _endsWithSpace = RegExp(r'[\s\n]$');
final RegExp _startsWithSpace = RegExp(r'^[\s\n]');

/// Tracks how much of the current dictation has already been written into the
/// note.
///
/// The Android recogniser reports the same utterance twice: first as interim
/// results that keep growing, then as a final result. It also ends a session on
/// its own after a pause, sometimes without ever sending a final result, so the
/// app has to be able to write down an interim segment and then carry on.
/// [take] returns only the words that are not in the note yet, which keeps a
/// long dictation complete without writing the same sentence twice.
class TranscriptAccumulator {
  String _committed = '';

  /// What has been handed to the note for the current segment.
  String get committed => _committed;

  void reset() => _committed = '';

  /// The part of [text] that still has to be inserted. Empty when the note
  /// already holds everything in it.
  String take(String text) {
    final spoken = text.trim();
    if (spoken.isEmpty) return '';

    if (_committed.isEmpty) {
      _committed = spoken;
      return spoken;
    }
    if (spoken == _committed) return '';

    // The usual case: interim results grow, so the new tail is what to insert.
    if (spoken.startsWith(_committed)) {
      final tail = spoken.substring(_committed.length).trim();
      _committed = spoken;
      return tail;
    }

    // The recogniser shortened its guess after we already wrote it down.
    // Keeping what is in the note beats retracting text the user has seen.
    if (_committed.startsWith(spoken)) return '';

    // A different utterance: treat it as a fresh segment.
    _committed = spoken;
    return spoken;
  }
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

  final needsLeadingSpace = before.isNotEmpty && !_endsWithSpace.hasMatch(before);
  final needsTrailingSpace = after.isNotEmpty && !_startsWithSpace.hasMatch(after);
  final insertion = '${needsLeadingSpace ? ' ' : ''}$spoken${needsTrailingSpace ? ' ' : ''}';

  return TextEditingValue(
    text: '$before$insertion$after',
    selection: TextSelection.collapsed(offset: before.length + insertion.length),
  );
}

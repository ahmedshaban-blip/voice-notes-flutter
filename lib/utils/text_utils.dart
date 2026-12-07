import 'package:flutter/widgets.dart';

/// Characters that carry no searchable meaning in Arabic: tashkeel, tatweel,
/// Quranic marks, and the bidi control characters that sneak in when text is
/// copied from other apps.
final RegExp _ignorable = RegExp(
  '[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u200B-\u200F\u202A-\u202E\uFEFF]',
);

final RegExp _rtlScript = RegExp(
  '[\u0590-\u05FF\u0600-\u06FF\u0700-\u074F\u0750-\u077F\u08A0-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]',
);

final RegExp _ltrScript = RegExp('[A-Za-z\u00C0-\u024F\u0370-\u058F]');

/// Normalises text for search: case, diacritics, and the letter variants that
/// people type interchangeably (أ إ آ ا, ى ي, ة ه, ؤ و, ئ ي).
String normalizeForSearch(String input) {
  var text = input.replaceAll(_ignorable, '').toLowerCase();
  text = text
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ٱ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ئ', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ة', 'ه');
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Direction of the first strong character, so a note written in Arabic reads
/// right-to-left even when it contains English words.
TextDirection detectDirection(
  String text, {
  TextDirection fallback = TextDirection.ltr,
}) {
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    if (_rtlScript.hasMatch(char)) return TextDirection.rtl;
    if (_ltrScript.hasMatch(char)) return TextDirection.ltr;
  }
  return fallback;
}

String firstLine(String text, {int maxLength = 60}) {
  final line = text.trim().split('\n').first.trim();
  if (line.length <= maxLength) return line;
  return '${line.substring(0, maxLength).trimRight()}…';
}

const List<String> _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Compact timestamp for list rows: time today, "Yesterday", then a date.
String formatStamp(DateTime stamp, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final day = DateTime(stamp.year, stamp.month, stamp.day);
  final difference = today.difference(day).inDays;

  String two(int v) => v.toString().padLeft(2, '0');

  if (difference == 0) return '${two(stamp.hour)}:${two(stamp.minute)}';
  if (difference == 1) return 'Yesterday';
  final month = _months[stamp.month - 1];
  if (stamp.year == reference.year) return '${stamp.day} $month';
  return '${stamp.day} $month ${stamp.year}';
}

String countLabel(int count) {
  if (count == 0) return 'No notes';
  if (count == 1) return '1 note';
  return '$count notes';
}

String wordCountLabel(String text) {
  final words = text.trim().isEmpty
      ? 0
      : text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  if (words == 0) return '';
  return words == 1 ? '1 word' : '$words words';
}

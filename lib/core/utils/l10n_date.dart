import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';

/// Month names in the interface language. Written out rather than taken from
/// `intl` so a row never needs a formatter initialised before it can paint,
/// and so the list never shows a Latin month inside an Arabic screen.
const List<String> _monthsEn = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _monthsAr = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

String _two(int value) => value.toString().padLeft(2, '0');

/// A list row's timestamp: the time today, "Yesterday" yesterday, then the day
/// and the month in the interface language.
String listStamp(BuildContext context, DateTime stamp, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final day = DateTime(stamp.year, stamp.month, stamp.day);
  final difference = today.difference(day).inDays;

  if (difference == 0) {
    return formatClockTime(stamp, arabic: _isArabic(context));
  }
  if (difference == 1) return AppLocalizations.of(context).yesterday;

  final months = _isArabic(context) ? _monthsAr : _monthsEn;
  final month = months[stamp.month - 1];
  if (stamp.year == reference.year) return '${stamp.day} $month';
  return '${stamp.day} $month ${stamp.year}';
}

/// A clip's date, without the time: "11 Dec" / "11 ديسمبر".
String clipStamp(BuildContext context, DateTime stamp) {
  final months = _isArabic(context) ? _monthsAr : _monthsEn;
  return '${stamp.day} ${months[stamp.month - 1]}';
}

/// A clip's full stamp for the audio row.
String clipTimeStamp(BuildContext context, DateTime date) =>
    '${date.day}/${_two(date.month)} ${formatClockTime(date, arabic: _isArabic(context))}';

/// A duration as a readout: 0:14, 1:02.
String clock(Duration value) {
  final seconds = value.inSeconds;
  return '${seconds ~/ 60}:${_two(seconds % 60)}';
}

/// Wraps machine text so a number, a duration or a code keeps its own
/// direction inside an Arabic sentence: `00:14` must never read `14:00`.
class Readout extends StatelessWidget {
  const Readout(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(text, style: style, maxLines: 1, overflow: TextOverflow.clip),
    );
  }
}

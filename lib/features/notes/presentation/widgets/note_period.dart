import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';

/// The stretch of time a note falls into, newest first.
///
/// The list groups notes by when they were last written, because that is how
/// a person looks for one: "the thing I wrote yesterday", not "the note in
/// the Notes section". The windows are rolling, not calendar weeks: a note
/// from six days ago is in this week whatever weekday it is today, so the
/// heading never disagrees with the date printed on the card.
enum NotePeriod { today, yesterday, thisWeek, thisMonth, earlier }

NotePeriod notePeriodOf(DateTime stamp, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final day = DateTime(stamp.year, stamp.month, stamp.day);
  final days = today.difference(day).inDays;

  // A note stamped in the future (a clock that moved) is simply today's.
  if (days <= 0) return NotePeriod.today;
  if (days == 1) return NotePeriod.yesterday;
  if (days < 7) return NotePeriod.thisWeek;
  if (days < 30) return NotePeriod.thisMonth;
  return NotePeriod.earlier;
}

/// One heading and the notes under it.
class NoteRun {
  const NoteRun(this.period, this.notes);

  final NotePeriod period;
  final List<Note> notes;
}

/// Splits notes into runs in calendar order, keeping the order it was given
/// inside each run. Runs that hold nothing are left out.
List<NoteRun> groupByPeriod(List<Note> notes, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final buckets = <NotePeriod, List<Note>>{};
  for (final note in notes) {
    buckets
        .putIfAbsent(notePeriodOf(note.updated, now: reference), () => <Note>[])
        .add(note);
  }
  return <NoteRun>[
    for (final period in NotePeriod.values)
      if (buckets[period] != null && buckets[period]!.isNotEmpty)
        NoteRun(period, buckets[period]!),
  ];
}

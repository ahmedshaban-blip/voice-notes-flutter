import 'package:voicenotesflutter/features/backup/data/models/backup_decode.dart';

class BackupProgress {
  const BackupProgress({
    required this.label,
    this.done = 0,
    this.total = 0,
    this.bytes = 0,
  });

  /// What is happening: "Packing voice clips", "Unpacking voice clips".
  final String label;

  /// Clips handled so far, and how many there are.
  final int done;
  final int total;

  /// How much audio has been written so far.
  final int bytes;

  /// 0 to 1, or null when the work cannot say how long it is (one file, or
  /// nothing to count yet).
  double? get fraction =>
      total <= 0 ? null : (done / total).clamp(0.0, 1.0);

  String get detail {
    if (total <= 0) return label;
    final size = bytes > 0 ? ' · ${describeBytes(bytes)}' : '';
    return '$label $done of $total$size';
  }
}

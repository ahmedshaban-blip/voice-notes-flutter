part of 'notes_page.dart';

/// A small sheet that says what the backup or the restore is doing, with a bar
/// that fills as each clip is packed or unpacked. It cannot be dismissed: the
/// work finishes in a moment and then the sheet closes itself.
class _BackupProgressSheet extends StatelessWidget {
  const _BackupProgressSheet({required this.progress, required this.title});

  final ValueListenable<BackupProgress> progress;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: colors.bg,
        title: Text(
          title,
          style: AppText.display.copyWith(
            fontSize: AppTypeSize.s20,
            color: colors.ink,
          ),
        ),
        content: ValueListenableBuilder<BackupProgress>(
          valueListenable: progress,
          builder: (context, value, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                LinearProgressIndicator(
                  value: value.fraction,
                  minHeight: 2,
                  backgroundColor: colors.track,
                  color: colors.signal,
                ),
                const SizedBox(height: Space.s16),
                Text(
                  value.detail,
                  style: AppText.metaBase.copyWith(color: colors.ink2),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

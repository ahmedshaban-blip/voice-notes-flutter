import 'package:material_ui/material_ui.dart';

import '../models/recording.dart';
import '../theme/app_theme.dart';

/// The audio strip above the dictation dock: what was kept for this note, a
/// play/pause button, and the re-transcribe action with its honest label.
class RecordingRow extends StatelessWidget {
  const RecordingRow({
    super.key,
    required this.recording,
    required this.playing,
    required this.position,
    required this.total,
    required this.busy,
    required this.onPlay,
    required this.onReTranscribe,
    required this.onDelete,
    this.hint,
  });

  final Recording? recording;
  final bool playing;
  final Duration position;
  final Duration total;
  final bool busy;
  final VoidCallback? onPlay;
  final VoidCallback? onReTranscribe;
  final VoidCallback? onDelete;

  /// One short line about what the platform can and cannot do.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final has = recording != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              _RoundAction(
                key: const ValueKey<String>('audio-play'),
                icon: !has
                    ? Icons.graphic_eq_rounded
                    : (playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                tooltip: has
                    ? (playing ? 'Pause the saved audio' : 'Play the saved audio')
                    : 'No audio saved for this note',
                onPressed: has ? onPlay : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      has
                          ? 'Saved audio  ·  ${_stamp(recording!)}'
                          : 'No audio saved for this note',
                      style: AppText.label(colors).copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: has ? colors.ink : colors.inkFaint,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      has && total > Duration.zero
                          ? '${_clock(position)} / ${_clock(total)}'
                          : (has
                              ? '${_clock(Duration(milliseconds: recording!.durationMs))} recorded'
                              : 'Audio is kept when the recorder can run during dictation.'),
                      style: AppText.meta(colors),
                    ),
                  ],
                ),
              ),
              if (has)
                TextButton(
                  key: const ValueKey<String>('audio-retranscribe'),
                  onPressed: busy ? null : onReTranscribe,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: AppText.button(colors).copyWith(fontSize: 12.5),
                  ),
                  child: Text(busy ? 'Working…' : 'Re-transcribe'),
                ),
              if (has)
                IconButton(
                  key: const ValueKey<String>('audio-delete'),
                  onPressed: onDelete,
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 17, color: colors.inkFaint),
                  tooltip: 'Delete the audio, keep the note',
                  splashRadius: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
            ],
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(left: 42, right: 8, top: 2),
              child: Text(
                hint!,
                style: AppText.meta(colors).copyWith(height: 1.5),
              ),
            ),
        ],
      ),
    );
  }

  static String _stamp(Recording recording) {
    final date = recording.created;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.day}/${two(date.month)} ${two(date.hour)}:${two(date.minute)}';
  }

  static String _clock(Duration value) {
    final seconds = value.inSeconds;
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '$minutes:${rest.toString().padLeft(2, '0')}';
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: Material(
        color: enabled ? colors.accentWash : Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              icon,
              size: 18,
              color: enabled ? colors.accent : colors.inkFaint,
            ),
          ),
        ),
      ),
    );
  }
}

part of 'recordings_panel.dart';

extension _PanelSheet on RecordingsPanel {
  void _showAll(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.of(context).bg,
      builder: (sheetContext) {
        final colors = AppColors.of(sheetContext);
        final l10n = AppLocalizations.of(sheetContext);
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              Space.gutter,
              Space.s12,
              Space.gutter,
              Space.s16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.line2,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: Space.s16),
                Text(
                  l10n.clipsSheetTitle(recordings.length),
                  style: AppText.display.copyWith(
                    fontSize: AppTypeSize.s20,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: Space.s8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (var index = 0; index < recordings.length; index++)
                          ClipRow(
                            recording: recordings[index],
                            index: index + 1,
                            playing: loadedId == recordings[index].id &&
                                playingId == recordings[index].id,
                            position: loadedId == recordings[index].id
                                ? position
                                : Duration.zero,
                            total: loadedId == recordings[index].id &&
                                    total > Duration.zero
                                ? total
                                : Duration(
                                    milliseconds:
                                        recordings[index].durationMs,
                                  ),
                            busy: busyId == recordings[index].id,
                            missing: missing.contains(recordings[index].id),
                            showTranscribe: canTranscribe,
                            note: notes[recordings[index].id],
                            onPlay: () => onPlay(recordings[index]),
                            onTranscribe: () =>
                                onTranscribe(recordings[index]),
                            onDelete: () => onDelete(recordings[index]),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

part of 'notes_page.dart';

extension _BackupActions on _NotesPageState {
  Future<void> _backup() async {
    final l10n = AppLocalizations.of(context);
    try {
      final result = await _withProgress(
        l10n.backupTitle,
        (report) => widget.backupService.save(
          widget.controller.document,
          recordings: widget.controller.recordings,
          onProgress: report,
          labels: BackupLabels.of(l10n),
        ),
      );
      if (!mounted) return;
      if (result.cancelled) {
        _show(l10n.backupCancelled);
        return;
      }
      final size = describeBytes(result.bytes);
      final clips = result.clips == 0
          ? l10n.backupNoClips
          : l10n.backupClips(result.clips);
      final missing = result.missingClips == 0
          ? ''
          : ' ${l10n.backupMissing(result.missingClips)}';
      _show(l10n.backupSavedAs(result.fileName ?? '', size, clips, missing));
    } catch (error) {
      if (!mounted) return;
      _showError(
        l10n.backupFailed('$error'),
        retry: () => unawaited(_backup()),
      );
    }
  }

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    try {
      final backup = await _withProgress(
        l10n.restoreTitle,
        (report) => widget.backupService.pickBackup(
          onProgress: report,
          labels: BackupLabels.of(l10n),
        ),
      );
      if (!mounted) return;
      if (backup == null) {
        _show(l10n.restoreCancelled);
        return;
      }
      final added = widget.controller.importDocument(backup.document);
      final clips = await widget.controller.importRecordings(backup.recordings);
      if (!mounted) return;
      if (added == 0 && clips == 0) {
        _show(l10n.nothingNew);
        return;
      }
      _show(_restoreMessage(l10n, added, clips, backup));
    } on FormatException {
      if (!mounted) return;
      _showError(l10n.notABackup, retry: () => unawaited(_restore()));
    } catch (error) {
      if (!mounted) return;
      _showError(
        l10n.restoreFailed('$error'),
        retry: () => unawaited(_restore()),
      );
    }
  }

  /// What a restore did, in one line, including the honest part: an old JSON
  /// backup never carried audio, and a clip the file mentioned can be missing.
  String _restoreMessage(
    AppLocalizations l10n,
    int notes,
    int clips,
    BackupRestore backup,
  ) {
    final notePart = notes > 0 ? l10n.restoreNotesPart(notes) : null;
    final clipPart = clips > 0 ? l10n.restoreClipsPart(clips) : null;
    final parts = notePart == null
        ? (clipPart ?? '')
        : (clipPart == null ? notePart : l10n.andJoin(notePart, clipPart));
    final head = l10n.restoredHead(parts);
    if (backup.legacy) return l10n.restoredLegacy(head);
    if (backup.skippedAudio > 0) {
      return l10n.restoredSkipped(head, backup.skippedAudio);
    }
    return head;
  }
}

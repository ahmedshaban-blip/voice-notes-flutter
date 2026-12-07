import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_result.dart';

import '../models/note.dart';
import '../models/recording.dart';
import '../services/audio_service.dart';
import '../services/speech_service.dart';
import '../state/notes_controller.dart';
import '../theme/app_theme.dart';
import '../utils/text_utils.dart';
import '../utils/transcript.dart';
import 'app_icon_button.dart';
import 'collection_bar.dart';
import 'language_chip.dart';
import 'language_sheet.dart';
import 'mic_button.dart';
import 'recording_row.dart';
import 'saved_flash.dart';

/// One note open for editing. Dictation inserts at the caret, so he can speak,
/// fix a word by hand, and carry on speaking.
class NoteEditor extends StatefulWidget {
  const NoteEditor({
    super.key,
    required this.note,
    required this.controller,
    required this.speech,
    required this.onDeleted,
    required this.onMessage,
    this.onBack,
    this.recorder,
    this.player,
  });

  final Note note;
  final NotesController controller;
  final SpeechService speech;
  final VoidCallback onDeleted;
  final void Function(String message) onMessage;
  final VoidCallback? onBack;

  /// Injected in tests; the app lets the editor build its own.
  final AudioRecorderService? recorder;
  final AudioPlayerService? player;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> with WidgetsBindingObserver {
  late final TextEditingController _title =
      TextEditingController(text: widget.note.title);
  late final TextEditingController _body =
      TextEditingController(text: widget.note.body);
  final FocusNode _bodyFocus = FocusNode();
  final ValueNotifier<double> _level = ValueNotifier<double>(0);

  // Built on first use: a note with no audio must never touch the plugins,
  // which keeps the editor harmless in tests and on a phone with no mic.
  AudioRecorderService? _recorderInstance;
  AudioPlayerService? _playerInstance;

  AudioRecorderService get _recorder =>
      _recorderInstance ??= widget.recorder ?? AudioRecorderService();
  AudioPlayerService get _player =>
      _playerInstance ??= widget.player ?? AudioPlayerService();

  /// The file the current dictation is being written to, if the recorder
  /// managed to start. The Android recogniser owns the microphone, so this can
  /// fail; the dictation still runs, it just has no audio behind it.
  String? _audioFileName;
  String? _audioPath;
  Recording? _recording;
  bool _audioBusy = false;
  String? _audioHint;

  bool _listening = false;
  bool _wantsListening = false;

  /// Counts listening sessions, so a late callback from a session that already
  /// ended cannot write into the note a second time.
  int _session = 0;

  /// The dictation segment currently being written into the note: where it
  /// starts, what text sits there, and the words it represents.
  int? _segStart;
  String _segText = '';
  String _segWords = '';
  bool _statusIsError = false;
  String _interim = '';
  String? _status;
  int _silentRestarts = 0;
  Timer? _restartTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadAudio());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      // The recogniser must not keep the microphone while the app is away.
      unawaited(_stopDictation());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _restartTimer?.cancel();
    unawaited(widget.speech.cancel());
    unawaited(_recorderInstance?.cancel());
    unawaited(_playerInstance?.dispose());
    _level.dispose();
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ audio

  /// Loads whatever audio is already saved for this note.
  Future<void> _loadAudio() async {
    final latest = widget.controller.latestRecordingFor(widget.note.id);
    if (latest == null) {
      if (mounted) {
        setState(() {
          _recording = null;
          _audioPath = null;
        });
      }
      return;
    }
    final path = await widget.controller.pathOf(latest);
    final loaded = await _player.load(
      path,
      onChange: () {
        if (mounted) setState(() {});
      },
    );
    if (!mounted) return;
    setState(() {
      _recording = latest;
      _audioPath = loaded ? path : null;
    });
  }

  Future<void> _startAudio() async {
    final name = newRecordingFileName();
    _audioFileName = name;
    try {
      final path = await widget.controller.newRecordingPath(name);
      final started = await _recorder.start(path);
      if (!started) _audioFileName = null;
    } catch (_) {
      // No recorder on this device, or no room for the file: dictate anyway.
      _audioFileName = null;
    }
  }

  Future<void> _finishAudio() async {
    final name = _audioFileName;
    _audioFileName = null;
    if (name == null) return;
    final int ms;
    try {
      ms = await _recorder.stop();
    } catch (_) {
      return;
    }
    if (ms < 500) {
      // A tap that recorded nothing: keep the note clean and drop the file.
      await widget.controller.recordingsRepository.deleteFiles(<String>[name]);
      return;
    }
    await widget.controller.addRecording(
      Recording(
        id: newRecordingId(),
        noteId: widget.note.id,
        fileName: name,
        durationMs: ms,
        created: DateTime.now(),
      ),
    );
    await _loadAudio();
  }

  Future<void> _togglePlayback() async {
    if (_audioPath == null) return;
    await _player.play();
    if (mounted) setState(() {});
  }

  Future<void> _deleteAudio() async {
    final recording = _recording;
    if (recording == null) return;
    await _player.stop();
    await widget.controller.removeRecording(recording.id);
    if (!mounted) return;
    setState(() {
      _recording = null;
      _audioPath = null;
    });
    widget.onMessage('Audio deleted. The note is untouched.');
  }

  /// Re-transcribes by playing the saved audio out loud while the recogniser
  /// listens. Android's recogniser reads the microphone, not a file, so this is
  /// the only route that works on every phone; it is labelled as such.
  Future<void> _reTranscribe() async {
    final recording = _recording;
    if (recording == null || _audioPath == null) return;
    if (_wantsListening) await _stopDictation();
    setState(() {
      _audioBusy = true;
      _status = 'Playing the saved audio so the recogniser can hear it.';
      _statusIsError = false;
      _interim = '';
      _audioHint = null;
    });
    _closeSegment();
    _wantsListening = true;
    // Try to keep the audio of this dictation. On most Android phones the
    // recogniser holds the microphone, so this may refuse; dictation carries on
    // either way and the note simply has no audio behind it.
    await _startAudio();
    await _listenOnce();
    await _player.stop();
    await _player.play();
    if (mounted) setState(() {});

    // The recogniser hears the speaker, so stop when the audio has played out.
    final listenFor = Duration(milliseconds: recording.durationMs + 1500);
    _restartTimer?.cancel();
    _restartTimer = Timer(listenFor, () {
      if (!mounted) return;
      setState(() => _audioBusy = false);
      unawaited(_stopDictation(status: 'Done. Check the words it heard.'));
    });
  }

  // ---------------------------------------------------------------- editing

  void _onTitleChanged(String value) {
    widget.controller.editNote(widget.note.id, title: value);
    setState(() {});
  }

  void _onBodyChanged(String value) {
    widget.controller.editNote(widget.note.id, body: value);
    setState(() {});
  }

  Future<void> _copyNote() async {
    final text = <String>[
      if (_title.text.trim().isNotEmpty) _title.text.trim(),
      if (_body.text.trim().isNotEmpty) _body.text.trim(),
    ].join('\n\n');
    if (text.isEmpty) {
      widget.onMessage('This note is empty');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    widget.onMessage('Copied to clipboard');
  }

  Future<void> _confirmDelete() async {
    final colors = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this note?'),
        content: const Text('It will be removed from this phone. This cannot be undone.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: AppText.button(colors).copyWith(color: colors.inkMuted),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.signal,
              foregroundColor: colors.signalInk,
            ),
            child: Text(
              'Delete',
              style: AppText.button(colors).copyWith(color: colors.signalInk),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _stopDictation();
    widget.controller.deleteNote(widget.note.id);
    widget.onDeleted();
  }

  // -------------------------------------------------------------- dictation

  Future<void> _startDictation() async {
    if (_wantsListening) return;
    HapticFeedback.selectionClick();
    setState(() {
      _status = null;
      _statusIsError = false;
      _interim = '';
      _silentRestarts = 0;
    });
    _closeSegment();
    _wantsListening = true;
    await _listenOnce();
  }

  Future<void> _listenOnce() async {
    if (!_wantsListening || !mounted) return;
    final session = ++_session;
    final started = await widget.speech.startListening(
      localeId: widget.controller.settings.localeId,
      onResult: (result) => _onSpeechResult(session, result),
      onProblem: (problem) => _onSpeechProblem(session, problem),
      onLevel: (level) => _level.value = level,
      onStatus: (status) => _onSpeechStatus(session, status),
    );
    if (!mounted) return;
    setState(() {
      _listening = started;
      if (started) {
        _status = 'Listening. Speak now.';
        _statusIsError = false;
      }
    });
  }

  void _onSpeechResult(int session, SpeechRecognitionResult result) {
    if (!mounted || session != _session) return;
    final words = result.recognizedWords;
    if (!result.finalResult) {
      // The recogniser is still thinking, but these are the words it believes,
      // and the user can already see them. Put them in the note straight away:
      // waiting for a final result that may never come is how text was lost.
      setState(() => _interim = words.trim());
      _writeSegment(words);
      return;
    }
    _silentRestarts = 0;
    if (words.trim().isNotEmpty) _writeSegment(words);
    _closeSegment();
    setState(() {
      _interim = '';
      _status = 'Listening. Speak now.';
      _statusIsError = false;
    });
  }

  /// Writes the current guess into the note. A guess that continues the last
  /// one replaces it in place, so nothing is duplicated; a guess that starts a
  /// new phrase is inserted after it, so nothing is lost.
  void _writeSegment(String words) {
    final spoken = words.trim();
    if (spoken.isEmpty) return;
    final same = _segStart != null &&
        _segText.isNotEmpty &&
        isSameSegment(spoken, _segWords);
    final write = writeSegment(
      _body.value,
      words: spoken,
      start: _segStart,
      previous: _segText,
      replace: same,
    );
    _segStart = write.start;
    _segText = write.inserted;
    _segWords = spoken;
    if (write.value.text == _body.text) return;
    _body.value = write.value;
    widget.controller.editNote(widget.note.id, body: write.value.text);
  }

  /// Ends the current segment. Its words stay in the note; the next ones start
  /// a new segment instead of overwriting them.
  void _closeSegment() {
    _segStart = null;
    _segText = '';
    _segWords = '';
  }

  void _onSpeechProblem(int session, SpeechProblem problem) {
    if (!mounted || session != _session) return;
    if (problem.isSilence) {
      _closeSegment();
      _silentRestarts++;
      if (_wantsListening && _silentRestarts <= 3) {
        _scheduleRestart();
      } else if (_wantsListening) {
        unawaited(_stopDictation(status: 'Stopped — nothing was heard.'));
      }
      return;
    }
    unawaited(_stopDictation(status: problem.message, isError: true));
  }

  void _onSpeechStatus(int session, String status) {
    if (!mounted || session != _session) return;
    if (status == 'listening') {
      if (!_listening) setState(() => _listening = true);
      return;
    }
    if (status == 'done' || status == 'notListening') {
      // The session ended on its own: its words are already in the note, so
      // close the segment and open a new one.
      _closeSegment();
      setState(() => _interim = '');
      if (_listening) setState(() => _listening = false);
      // The Android recogniser ends a session after a pause; keep the session
      // open across pauses until he stops it.
      if (_wantsListening) _scheduleRestart();
    }
  }

  void _scheduleRestart() {
    if (_restartTimer?.isActive ?? false) return;
    _restartTimer = Timer(const Duration(milliseconds: 350), () {
      if (_wantsListening && mounted) unawaited(_listenOnce());
    });
  }

  Future<void> _stopDictation({String? status, bool isError = false}) async {
    _wantsListening = false;
    _restartTimer?.cancel();
    _closeSegment();
    await widget.speech.stop();
    await _finishAudio();
    if (!mounted) return;
    setState(() {
      _listening = false;
      _interim = '';
      _level.value = 0;
      _status = status;
      _statusIsError = isError;
    });
  }

  void _toggleDictation() {
    if (_wantsListening) {
      unawaited(_stopDictation());
    } else {
      unawaited(_startDictation());
    }
  }

  void _onHoldStart() {
    if (!_wantsListening) unawaited(_startDictation());
  }

  void _onHoldEnd() {
    if (_wantsListening) unawaited(_stopDictation());
  }

  Future<void> _pickLanguage() async {
    final wasListening = _wantsListening;
    if (wasListening) await _stopDictation();
    if (!mounted) return;
    await showLanguageSheet(context, controller: widget.controller);
    if (wasListening) unawaited(_startDictation());
  }

  // ------------------------------------------------------------------- view

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bodyDirection = detectDirection(
      _body.text,
      fallback: detectDirection(_title.text),
    );

    return Column(
      children: <Widget>[
        _topBar(colors),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 6),
                      child: TextField(
                        key: const ValueKey<String>('note-title'),
                        controller: _title,
                        onChanged: _onTitleChanged,
                        autofocus: widget.note.isBlank,
                        textInputAction: TextInputAction.next,
                        textDirection: detectDirection(_title.text),
                        cursorColor: colors.accent,
                        cursorWidth: 1.6,
                        style: AppText.displayTitle(colors),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: 'Title  ·  العنوان',
                          hintStyle: AppText.displayTitle(colors)
                              .copyWith(color: colors.inkFaint),
                        ),
                      ),
                    ),
                    Container(height: 1, color: colors.line),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('note-body'),
                        controller: _body,
                        focusNode: _bodyFocus,
                        onChanged: _onBodyChanged,
                        expands: true,
                        maxLines: null,
                        minLines: null,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        textAlignVertical: TextAlignVertical.top,
                        textDirection: bodyDirection,
                        cursorColor: colors.accent,
                        cursorWidth: 1.6,
                        style: AppText.body(colors),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 18),
                          hintText:
                              'Type here, or hold the mic and speak.\nاكتب هنا، أو المس المايك واتكلم.',
                          hintStyle: AppText.body(colors)
                              .copyWith(color: colors.inkFaint),
                        ),
                      ),
                    ),
                    _interimLine(colors, bodyDirection),
                  ],
                ),
              ),
            ),
          ),
        ),
        RecordingRow(
          recording: _recording,
          playing: _recording == null ? false : _player.playing,
          position: _recording == null ? Duration.zero : _player.position,
          total: _recording == null ? Duration.zero : _player.total,
          busy: _audioBusy,
          hint: _audioHint,
          onPlay: _recording == null ? null : _togglePlayback,
          onReTranscribe: _reTranscribe,
          onDelete: _deleteAudio,
        ),
        _dock(colors, bodyDirection),
      ],
    );
  }

  Widget _topBar(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 4),
      child: Row(
        children: <Widget>[
          if (widget.onBack != null)
            AppIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'All notes',
              onPressed: widget.onBack!,
            ),
          const SizedBox(width: 6),
          SavedFlash(controller: widget.controller),
          const Spacer(),
          AppIconButton(
            key: const ValueKey<String>('move-note'),
            icon: widget.note.collectionId == null
                ? Icons.folder_outlined
                : Icons.folder_rounded,
            tooltip: 'Move to collection  ·  ${widget.controller.collectionName(widget.note.collectionId)}',
            onPressed: () => showMoveSheet(
              context,
              controller: widget.controller,
              note: widget.note,
            ),
          ),
          AppIconButton(
            key: const ValueKey<String>('pin-note'),
            icon: widget.note.pinned
                ? Icons.push_pin_rounded
                : Icons.push_pin_outlined,
            tooltip: widget.note.pinned ? 'Unpin' : 'Pin to top',
            color: widget.note.pinned ? colors.signal : null,
            onPressed: () => widget.controller.togglePin(widget.note.id),
          ),
          AppIconButton(
            key: const ValueKey<String>('copy-note'),
            icon: Icons.copy_rounded,
            tooltip: 'Copy note',
            onPressed: _copyNote,
          ),
          AppIconButton(
            key: const ValueKey<String>('delete-note'),
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete note',
            color: colors.signal,
            onPressed: _confirmDelete,
          ),
        ],
      ),
    );
  }

  Widget _interimLine(AppColors colors, TextDirection direction) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 160),
      alignment: Alignment.topCenter,
      child: _interim.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 7, right: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.signal,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _interim,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textDirection: direction,
                      style: AppText.preview(colors).copyWith(
                        fontStyle: FontStyle.italic,
                        color: colors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _dock(AppColors colors, TextDirection direction) {
    final words = wordCountLabel(_body.text);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              MicButton(
                listening: _wantsListening,
                level: _level,
                onTap: _toggleDictation,
                onHoldStart: _onHoldStart,
                onHoldEnd: _onHoldEnd,
              ),
              const SizedBox(width: 10),
              LanguageChip(
                localeId: widget.controller.settings.localeId,
                onTap: _pickLanguage,
              ),
              const SizedBox(width: 8),
              if (words.isNotEmpty)
                Expanded(
                  child: Text(
                    words,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.meta(colors),
                  ),
                )
              else
                const Spacer(),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.topCenter,
            child: _status == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          _statusIsError
                              ? Icons.error_outline_rounded
                              : Icons.info_outline_rounded,
                          size: 14,
                          color: _statusIsError ? colors.signal : colors.inkFaint,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _status!,
                            textDirection: direction,
                            style: AppText.meta(colors).copyWith(
                              height: 1.45,
                              color: _statusIsError ? colors.signal : colors.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

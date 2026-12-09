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
import 'recordings_panel.dart';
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

  /// Every recording kept for this note, newest first, and which one the
  /// player holds.
  List<Recording> _clips = const <Recording>[];
  String? _loadedId;
  String? _playingId;
  bool _audioBusy = false;
  String? _audioHint;

  /// The row whose action is running right now, so only that row shows
  /// "Working…" and the rest of the panel stays usable.
  String? _busyId;

  /// What a row should say about itself: why it could not play, what it is
  /// doing, why it stopped. Keyed by recording id.
  final Map<String, String> _rowNotes = <String, String>{};

  /// Recordings whose audio is no longer on this phone.
  Set<String> _missing = <String>{};

  /// The hard deadline for one transcribe, armed before the first await, so no
  /// stalled plugin call can leave a row on "Working…" for ever.
  Timer? _transcribeWatchdog;

  /// True while a transcribe owns the recogniser, so a dropped session is
  /// reported on the row by the transcribe instead of ending dictation.
  bool _transcribing = false;

  /// The reason the recogniser gave up during the current transcribe.
  SpeechProblem? _transcribeProblem;

  /// The window the recogniser listens while a clip plays out loud, and the
  /// await that ends it. Fields, not locals, so closing the editor ends it.
  Timer? _listenWindow;
  Completer<void>? _listenWindowDone;

  /// One clip load wins: an older, slower answer never blanks a newer one.
  int _clipLoads = 0;

  /// One transcribe wins: a call that was ended by its watchdog must not clear
  /// the deadline of the run that replaced it.
  int _transcribeRuns = 0;

  /// The voice clip the standalone recorder is capturing right now.
  bool _clipRecording = false;

  /// One clip start wins: a start that the microphone prompt interrupted, or
  /// one that a stop overtook, must not bring the timer back.
  int _clipRuns = 0;
  String? _clipFileName;
  Duration _clipElapsed = Duration.zero;
  Timer? _clipTicker;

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
    widget.controller.addListener(_onRecordingsChanged);
    unawaited(_loadClips());
  }

  /// Keeps the panel in step with the recordings the controller holds: a note
  /// can gain one (a dictation that just ended) or lose one while it is open.
  void _onRecordingsChanged() {
    final clips = widget.controller.recordingsFor(widget.note.id);
    if (clips.length == _clips.length) {
      var same = true;
      for (var i = 0; i < clips.length; i++) {
        if (clips[i].id != _clips[i].id) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    unawaited(_loadClips());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    final reallyAway = state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    // The recogniser must not keep the microphone while the app is away. A
    // transcribe is the exception while the app is still on screen: it is
    // hearing a clip play out loud, not him, so a dialog or the shade must not
    // end it. Its own deadline ends it if it stalls.
    if (!_transcribing || reallyAway) unawaited(_stopDictation());
    // A voice clip ends only when the app really leaves the screen. `inactive`
    // is also what the microphone permission dialog, the notification shade or
    // any system overlay looks like, and ending the take on that killed the
    // recording at the very moment permission was granted: the counter went
    // back to zero and nothing was captured.
    if (reallyAway) {
      unawaited(_stopClip(
        because: 'Recording stopped because the app left the screen.',
      ));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onRecordingsChanged);
    _restartTimer?.cancel();
    _clipTicker?.cancel();
    _transcribeWatchdog?.cancel();
    _closeListenWindow();
    unawaited(widget.speech.cancel());
    unawaited(_recorderInstance?.release());
    unawaited(_playerInstance?.dispose());
    _level.dispose();
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ audio

  /// Loads the recordings of this note and puts the newest into the player, so
  /// its row shows a length straight away.
  ///
  /// One load wins. The controller notifies listeners before it saves, so a
  /// clip can arrive while an earlier load is still in flight; the stale answer
  /// is dropped instead of blanking the row the newer one filled.
  Future<void> _loadClips() async {
    final generation = ++_clipLoads;
    final clips = widget.controller.recordingsFor(widget.note.id);
    if (!mounted) return;
    // The rows go up first: a phone whose player is slow, or refuses the file,
    // must never hide the recordings that are already saved.
    setState(() {
      _clips = clips;
      if (clips.isEmpty) {
        _loadedId = null;
        _playingId = null;
      }
    });
    if (clips.isEmpty) return;

    // Which of them still have audio on disk, so a row never offers a play
    // button over a file that is not there.
    final missing = <String>{};
    for (final clip in clips) {
      final problem = await widget.controller.fileProblem(clip);
      if (problem != null) {
        missing.add(clip.id);
        _rowNotes[clip.id] = problem;
      }
    }
    if (!mounted || generation != _clipLoads) return;
    setState(() => _missing = missing);

    final first = clips.first;
    if (missing.contains(first.id)) {
      setState(() {
        _loadedId = null;
        _playingId = null;
      });
      return;
    }
    final path = await widget.controller.pathOf(first);
    final result = await _player.load(path, onChange: _onPlayerChanged);
    if (!mounted || generation != _clipLoads) return;
    setState(() {
      if (result.ok) {
        _loadedId = first.id;
      } else {
        _loadedId = null;
        _playingId = null;
        final error = result.error;
        if (error != null) _rowNotes[first.id] = error;
      }
    });
  }

  void _onPlayerChanged() {
    if (!mounted) return;
    setState(() {
      _playingId = _player.playing ? _loadedId : null;
    });
  }

  /// Plays or pauses one recording. Only one plays at a time: a row that is
  /// not the loaded one replaces whatever the player held. A failure is
  /// written on the row instead of being swallowed.
  Future<void> _togglePlayback(Recording recording) async {
    if (_audioBusy) return;
    final id = recording.id;
    if (_missing.contains(id)) {
      setState(() => _rowNotes[id] =
          'The audio file is missing from this phone, so there is nothing to play.');
      return;
    }
    setState(() => _rowNotes.remove(id));
    // Reload when the player no longer holds this file, not only when another
    // row was the last one loaded.
    if (_loadedId != id || !_player.hasSource) {
      final path = await widget.controller.pathOf(recording);
      final result = await _player.load(path, onChange: _onPlayerChanged);
      if (!mounted) return;
      if (!result.ok) {
        if (result.superseded) return;
        setState(() {
          _loadedId = null;
          _playingId = null;
          _rowNotes[id] = result.error ?? 'That recording could not be opened.';
        });
        return;
      }
      setState(() {
        _loadedId = id;
        _audioHint = null;
      });
    }
    final problem = await _player.play();
    if (!mounted) return;
    setState(() {
      _playingId = _player.playing ? id : null;
      if (problem == null) {
        _rowNotes.remove(id);
      } else {
        _rowNotes[id] = problem;
      }
    });
  }

  /// Removes one recording and its file. The note and the other recordings
  /// stay exactly as they are.
  Future<void> _deleteClip(Recording recording) async {
    await _player.stop();
    await widget.controller.removeRecording(recording.id);
    _rowNotes.remove(recording.id);
    _missing = <String>{..._missing}..remove(recording.id);
    if (!mounted) return;
    setState(() => _playingId = null);
    await _loadClips();
    widget.onMessage('Recording deleted. The note is untouched.');
  }

  /// Starts a voice clip: the recorder alone, no recogniser, so the microphone
  /// is not shared with dictation and nothing is transcribed.
  Future<void> _startClip() async {
    if (_clipRecording || _audioBusy) return;
    if (_wantsListening) await _stopDictation();
    final run = ++_clipRuns;
    final recorder = _recorder;
    // This is the call that shows the microphone prompt on a phone that has
    // never granted it, so the start has to survive the dialog and the window
    // focus going away and coming back.
    final allowed = await recorder.hasPermission();
    if (!mounted || run != _clipRuns) return;
    if (!allowed) {
      setState(() {
        _status = 'Microphone permission is off. Allow it in Android settings, then try again.';
        _statusIsError = true;
      });
      return;
    }
    final name = newRecordingFileName();
    final String path;
    try {
      path = await widget.controller.newRecordingPath(name);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = 'Could not open a file for the recording: $error';
        _statusIsError = true;
      });
      return;
    }
    if (!mounted || run != _clipRuns) return;
    // If the phone ends the take on its own (another app takes the
    // microphone, a call arrives), the row says so instead of a timer that
    // keeps counting over a dead capture.
    recorder.onStopped = (reason) {
      if (!mounted || run != _clipRuns) return;
      unawaited(_stopClip(because: reason));
    };
    final started = await recorder.start(path);
    if (!mounted || run != _clipRuns) {
      if (started) await recorder.cancel();
      return;
    }
    if (!started) {
      await widget.controller.recordingsRepository.deleteFiles(<String>[name]);
      if (!mounted) return;
      final why = recorder.startError;
      setState(() {
        _status = why == null
            ? 'The recorder did not start. Close any other app using the microphone, then try again.'
            : 'The recorder did not start: $why';
        _statusIsError = true;
      });
      return;
    }
    // A start that answers yes but leaves the microphone closed would show a
    // counter running over nothing, so ask the recorder itself.
    final running = await recorder.isRunning();
    if (!mounted || run != _clipRuns || !running) {
      await recorder.cancel();
      await widget.controller.recordingsRepository.deleteFiles(<String>[name]);
      if (!mounted || run != _clipRuns) return;
      setState(() {
        _status = 'The recorder opened but is not capturing, so nothing was '
            'saved. Try again, or close the app that is using the microphone.';
        _statusIsError = true;
      });
      return;
    }
    _clipTicker?.cancel();
    _clipTicker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      setState(() => _clipElapsed = recorder.elapsed);
    });
    setState(() {
      _clipRecording = true;
      _clipFileName = name;
      _clipElapsed = Duration.zero;
      _status = 'Recording. Tap Stop when you are done.';
      _statusIsError = false;
      _audioHint = null;
    });
  }

  /// Ends the voice clip and keeps it in the note as its own row.
  ///
  /// [because] is set when the phone, not the user, ended the take, so the row
  /// says why instead of looking like a tap that captured nothing.
  Future<void> _stopClip({String? because}) async {
    if (!_clipRecording) return;
    _clipRuns++;
    _clipTicker?.cancel();
    _clipTicker = null;
    final recorder = _recorder;
    recorder.onStopped = null;
    final name = _clipFileName;
    _clipFileName = null;
    final int ms;
    try {
      ms = await recorder.stop();
    } catch (_) {
      if (mounted) setState(() => _clipRecording = false);
      return;
    }
    if (!mounted) return;
    setState(() => _clipRecording = false);
    if (name == null) return;
    if (ms < 500) {
      // A tap that captured nothing: no row, no file.
      await widget.controller.recordingsRepository.deleteFiles(<String>[name]);
      if (!mounted) return;
      setState(() {
        _status = because ??
            'Too short to keep. Try again and speak for a moment.';
        _statusIsError = because != null;
      });
      return;
    }
    await widget.controller.addRecording(
      Recording(
        id: newRecordingId(),
        noteId: widget.note.id,
        fileName: name,
        durationMs: ms,
        created: DateTime.now(),
        source: RecordingSource.standalone,
      ),
    );
    if (!mounted) return;
    setState(() {
      _status = because ??
          'Saved in this note. Play it, or transcribe it if you want the words.';
      _statusIsError = false;
    });
    widget.onMessage('Voice clip saved in this note.');
  }

  /// Adds the words of a recording to the note and keeps the audio where it is.
  ///
  /// One route: the clip plays out loud and the phone's recogniser listens to
  /// the speaker through `speech_to_text`, the same stack dictation uses. There
  /// used to be a second route through a recogniser of the app's own, and on
  /// his phone that one recogniser broke the app's binding to the recognition
  /// service for the rest of the session: dictation then failed with
  /// ERROR_SERVER until the app was force-closed. One stack, nothing to poison.
  ///
  /// Nothing here deletes the recording, and nothing can leave the row
  /// waiting: a watchdog armed before the first await always ends it with a
  /// reason.
  Future<void> _transcribeClip(Recording recording) async {
    if (_audioBusy) return;
    final id = recording.id;
    final run = ++_transcribeRuns;
    _transcribing = true;
    _transcribeProblem = null;
    setState(() {
      _audioBusy = true;
      _busyId = id;
      _audioHint = null;
      _rowNotes.remove(id);
      _status = 'Opening the clip…';
      _statusIsError = false;
      _interim = '';
    });

    // Armed before the first await, so nothing below (the file lookup, the
    // microphone hand-over, the player, the recogniser) can leave the row on
    // "Working…" without a reason.
    _transcribeWatchdog?.cancel();
    _transcribeWatchdog = Timer(
      _listenBudget(recording) * 2 + const Duration(seconds: 12),
      () => _endTranscribe(
        run,
        id,
        'Stopped: the phone did not answer in time.$_kKept',
        isError: true,
      ),
    );

    try {
      final path = await widget.controller.pathOf(recording);
      final problem = await widget.controller.fileProblem(recording);
      if (!mounted || run != _transcribeRuns) return;
      if (problem != null) {
        _missing = <String>{..._missing, id};
        _endTranscribe(run, id, problem, isError: true);
        return;
      }
      if (_clipRecording) await _stopClip();
      if (_wantsListening) await _stopDictation();
      if (!mounted || run != _transcribeRuns) return;
      await _transcribeByPlaying(recording, path, run);
    } catch (error) {
      if (!mounted || run != _transcribeRuns) return;
      _endTranscribe(
        run,
        id,
        'Transcribing failed: $error.$_kKept',
        isError: true,
      );
    } finally {
      // Only the run that still owns the row may clear its deadline and its
      // busy state; a watchdog-ended run finishing late must not cancel the
      // deadline of the one that replaced it.
      if (run == _transcribeRuns) {
        _transcribing = false;
        _transcribeWatchdog?.cancel();
        _transcribeWatchdog = null;
        if (mounted) {
          setState(() {
            _audioBusy = false;
            _busyId = null;
            _listening = false;
          });
        }
      }
    }
  }

  /// Said at the end of every failed transcribe.
  static const String _kKept =
      ' Nothing was transcribed. Your recording is still here.';

  /// Ends a transcribe that could not finish, and says why on the row.
  void _endTranscribe(int run, String id, String message, {bool isError = false}) {
    if (run != _transcribeRuns) return;
    _transcribing = false;
    _transcribeWatchdog?.cancel();
    _transcribeWatchdog = null;
    _closeListenWindow();
    _wantsListening = false;
    _restartTimer?.cancel();
    unawaited(widget.speech.cancel());
    unawaited(_player.stop());
    if (!mounted) return;
    setState(() {
      _audioBusy = false;
      _busyId = null;
      _listening = false;
      // A failure is said once, on the row it belongs to. The status line
      // keeps only calm endings.
      _status = isError ? null : message;
      _statusIsError = false;
      _rowNotes[id] = message;
      _playingId = null;
    });
  }

  /// How long the recogniser listens while the clip plays out loud.
  static Duration _listenBudget(Recording recording) =>
      Duration(milliseconds: (recording.durationMs + 4000).clamp(5000, 120000));

  /// Opens the listening window and returns the future that ends it.
  Future<void> _waitForListenWindow(Duration window) {
    _closeListenWindow();
    final done = Completer<void>();
    _listenWindowDone = done;
    _listenWindow = Timer(window, () {
      if (!done.isCompleted) done.complete();
    });
    return done.future;
  }

  /// Ends the listening window now, whatever stage it reached.
  void _closeListenWindow() {
    _listenWindow?.cancel();
    _listenWindow = null;
    final done = _listenWindowDone;
    _listenWindowDone = null;
    if (done != null && !done.isCompleted) done.complete();
  }

  void _phase(String text) {
    if (!mounted) return;
    setState(() {
      _status = text;
      _statusIsError = false;
    });
  }

  /// Plays the clip out loud and lets the one recogniser listen to it.
  ///
  /// Order matters: the player starts and must prove it is really playing
  /// (state playing and the play head moving) BEFORE the recogniser is
  /// opened. On his phone the recogniser, opened first, took the audio
  /// session and the player's play request never started. If playback cannot
  /// be confirmed the microphone is never opened.
  ///
  /// A dropped connection is retried once, a moment later.
  Future<void> _transcribeByPlaying(
    Recording recording,
    String path,
    int run,
  ) async {
    // stop() keeps the source flagged as loaded but leaves the player idle, so
    // an idle player is loaded again.
    if (_loadedId != recording.id || !_player.hasSource || _player.isIdle) {
      _phase('Opening the clip…');
      final result = await _player.load(path, onChange: _onPlayerChanged);
      if (!mounted) return;
      if (!result.ok) {
        if (result.superseded) return;
        _endTranscribe(
          run,
          recording.id,
          '${result.error ?? 'That recording could not be played.'}$_kKept',
          isError: true,
        );
        return;
      }
      setState(() => _loadedId = recording.id);
    }
    _closeSegment();

    final before = _body.text;
    SpeechProblem? failure;
    for (var attempt = 1; attempt <= 2; attempt++) {
      if (!mounted || run != _transcribeRuns) return;
      await _player.rewind();
      if (!mounted || run != _transcribeRuns) return;

      // 1. Prove the clip plays out loud. No microphone yet.
      _phase('Checking it plays out loud…');
      final problem = await _player.play(
        confirmWindow: const Duration(milliseconds: 1800),
      );
      if (!mounted || run != _transcribeRuns) return;
      if (problem != null) {
        _endTranscribe(run, recording.id, '$problem$_kKept', isError: true);
        return;
      }
      setState(() => _playingId = _player.playing ? recording.id : null);

      // 2. Only now open the recogniser, while the clip keeps playing.
      _transcribeProblem = null;
      _wantsListening = true;
      final done = _waitForListenWindow(_listenBudget(recording));
      var started = false;
      try {
        await _listenOnce().timeout(const Duration(seconds: 5));
        started = _listening;
      } on TimeoutException {
        started = false;
      }
      if (!mounted || run != _transcribeRuns) {
        _closeListenWindow();
        return;
      }
      if (!started) {
        _closeListenWindow();
        _wantsListening = false;
        failure = _transcribeProblem ??
            const SpeechProblem(
              SpeechProblemKind.unavailable,
              'The recogniser would not start',
            );
        break;
      }
      _phase(
        attempt == 1
            ? 'Playing it out loud. Keep the room quiet.'
            : 'Playing it out loud again. Keep the room quiet.',
      );
      // The recogniser hears the speaker, so stop once the clip has played out.
      await done;
      _closeListenWindow();
      _wantsListening = false;
      await _stopDictation();
      if (!mounted || run != _transcribeRuns) return;
      if (_body.text != before) {
        failure = null;
        break;
      }
      failure = _transcribeProblem;
      if (failure == null) {
        failure = const SpeechProblem(
          SpeechProblemKind.silence,
          'The recogniser heard no words',
        );
        break;
      }
      // A dropped connection, a recogniser that refused the session, or one
      // that was still busy can all be retried from a closed session.
      const retryable = <SpeechProblemKind>{
        SpeechProblemKind.server,
        SpeechProblemKind.session,
        SpeechProblemKind.busy,
      };
      if (!retryable.contains(failure.kind) || attempt == 2) break;
      _phase('The recogniser lost the session. Trying once more.');
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }

    if (!mounted || run != _transcribeRuns) return;
    if (failure == null) {
      setState(() {
        _playingId = null;
        _status = 'Transcribed from what the phone heard. The recording is '
            'still here.';
        _statusIsError = false;
      });
      widget.onMessage('Transcribed. The recording is still in the note.');
      return;
    }
    final reason = failure.message.replaceFirst(RegExp(r'\.$'), '');
    _endTranscribe(run, recording.id, '$reason.$_kKept', isError: true);
  }

  /// Keeps the audio of the dictation that is starting. The recogniser owns the
  /// microphone, so this can refuse; the dictation still runs without it.
  Future<void> _startAudio() async {
    final name = newRecordingFileName();
    _audioFileName = name;
    try {
      final path = await widget.controller.newRecordingPath(name);
      final started = await _recorder.start(path);
      if (!started) _audioFileName = null;
    } catch (_) {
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
        source: RecordingSource.dictation,
      ),
    );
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
    if (_wantsListening || _transcribing) return;
    // One microphone: a voice clip stops before the recogniser takes it.
    if (_clipRecording) await _stopClip();
    HapticFeedback.selectionClick();
    setState(() {
      _status = null;
      _statusIsError = false;
      _interim = '';
      _silentRestarts = 0;
    });
    _closeSegment();
    _wantsListening = true;
    // Keep the audio of this dictation, exactly as the app promises: the
    // recorder writes the file while the recogniser writes the words. On a
    // phone where Android will not give both the microphone, this refuses and
    // the dictation still runs, with no audio behind it.
    await _startAudio();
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
      // A transcribe keeps its own words on the row: the clip is what the
      // recogniser is hearing, not him.
      if (started && !_transcribing) {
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
      if (!_transcribing) {
        _status = 'Listening. Speak now.';
        _statusIsError = false;
      }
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
      // A pause inside the clip is not a failure: keep listening until the
      // listening window closes.
      if (_transcribing) return;
      _silentRestarts++;
      if (_wantsListening && _silentRestarts <= 3) {
        _scheduleRestart();
      } else if (_wantsListening) {
        unawaited(_stopDictation(status: 'Stopped — nothing was heard.'));
      }
      return;
    }
    // A transcribe decides for itself what to say and whether to try once
    // more, so record the reason and let its flow report it.
    if (_transcribing) {
      _transcribeProblem = problem;
      _closeSegment();
      _closeListenWindow();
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
    if (_transcribing) return;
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
        RecordingsPanel(
          recordings: _clips,
          recording: _clipRecording,
          elapsed: _clipElapsed,
          playingId: _playingId,
          loadedId: _loadedId,
          position: _player.position,
          total: _player.total,
          busyId: _busyId,
          notes: _rowNotes,
          missing: _missing,
          hint: _audioHint,
          onRecord: () => unawaited(_startClip()),
          onStopRecording: () => unawaited(_stopClip()),
          onPlay: (recording) => unawaited(_togglePlayback(recording)),
          onTranscribe: (recording) => unawaited(_transcribeClip(recording)),
          onDelete: (recording) => unawaited(_deleteClip(recording)),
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
                hearingClip: _transcribing,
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
                            textDirection: detectDirection(_status!),
                            textAlign: TextAlign.start,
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

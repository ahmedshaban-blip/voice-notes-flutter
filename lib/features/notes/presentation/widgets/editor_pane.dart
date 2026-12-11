import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_result.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/recordings/data/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/data/clip_transcriber.dart';
import 'package:voicenotesflutter/features/dictation/data/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/core/utils/transcript.dart';
import 'package:voicenotesflutter/core/widgets/app_icon_button.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_bar.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/language_chip.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/language_sheet.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/mic_button.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/recordings_panel.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/saved_flash.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';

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
    this.onError,
    this.footer,
    this.onBack,
    this.recorder,
    this.player,
    this.transcriber,
  });

  final Note note;
  final NotesCubit controller;
  final SpeechService speech;
  final VoidCallback onDeleted;
  final void Function(String message) onMessage;

  /// A failure the user has to act on: shown in the inline error line, with
  /// a retry when the same action can simply be run again.
  final void Function(String message, VoidCallback? retry)? onError;

  /// The error line itself. The page owns it, so it survives a rebuild.
  final Widget? footer;
  final VoidCallback? onBack;

  /// Injected in tests; the app lets the editor build its own.
  final AudioRecorderService? recorder;
  final AudioPlayerService? player;
  final ClipTranscriber? transcriber;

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
  AudioPlayerService? _transcribePlayerInstance;
  ClipTranscriber? _transcriberInstance;

  AudioRecorderService get _recorder =>
      _recorderInstance ??= widget.recorder ?? AudioRecorderService();
  AudioPlayerService get _player =>
      _playerInstance ??= widget.player ?? AudioPlayerService();

  /// The player a transcribe uses. It is a player of its own because it must
  /// ignore the audio focus the recogniser's service asks for when it opens the
  /// microphone; the ordinary player keeps obeying it, so a phone call still
  /// pauses a clip that is only being listened to by him.
  AudioPlayerService get _transcribePlayer => _transcribePlayerInstance ??=
      AudioPlayerService(
        handleInterruptions: false,
        handleAudioSessionActivation: false,
      );

  ClipTranscriber get _transcriber => _transcriberInstance ??=
      widget.transcriber ??
          ClipTranscriber(speech: widget.speech, player: _transcribePlayer);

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
  /// stalled native call can leave a row on "Working…" for ever.
  Timer? _transcribeWatchdog;

  /// Watches the recordings the cubit holds, so a clip that arrives while the
  /// note is open shows up.
  StreamSubscription<NotesState>? _recordingsSub;

  /// True while a transcribe is running: dictation cannot start on top of it,
  /// and nothing it does is reported as a dictation failure.
  bool _transcribing = false;

  /// Whether this phone can read a recording, and why not when it cannot.
  TranscribeSupport? _transcribeSupport;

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

  /// True while the delete confirmation bar is open under the top bar.
  bool _confirmDeleteOpen = false;

  /// The words for a clip whose file cannot be read. Captured once the context
  /// is ready, because initState loads the clips before that.
  FileProblemText _problemText = const FileProblemText();

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _problemText = FileProblemText.of(AppLocalizations.of(context));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recordingsSub = widget.controller.stream.listen((_) => _onRecordingsChanged());
    unawaited(_loadClips());
    unawaited(_checkTranscribeSupport());
  }

  /// Asks the phone once whether it can read a recording. A phone that cannot
  /// do it never offers the button, and the panel says why.
  Future<void> _checkTranscribeSupport() async {
    final support = await _transcriber.support();
    if (!mounted) return;
    setState(() {
      _transcribeSupport = support;
      _audioHint = support.available ? null : support.message;
    });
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
        because: _l10n.clipStoppedAway,
      ));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordingsSub?.cancel();
    _restartTimer?.cancel();
    _clipTicker?.cancel();
    _transcribeWatchdog?.cancel();
    unawaited(widget.speech.cancel());
    unawaited(_recorderInstance?.release());
    unawaited(_playerInstance?.dispose());
    unawaited(_transcribePlayerInstance?.dispose());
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
      final problem = await widget.controller.fileProblem(clip, text: _problemText);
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
          _l10n.missingAudioPlay);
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
          _rowNotes[id] = result.error ?? _l10n.couldNotOpen;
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
    widget.onMessage(_l10n.clipDeleted);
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
        _status = _l10n.micPermissionOff;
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
        _status = _l10n.recordFileFailed('$error');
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
            ? _l10n.recorderNotStarted
            : _l10n.recorderNotStartedWhy(why);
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
        _status = _l10n.recorderNotCapturing;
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
      _status = _l10n.recordingNow;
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
        _status = because ?? _l10n.tooShort;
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
      _status = because ?? _l10n.clipSavedStatus;
      _statusIsError = false;
    });
    widget.onMessage(_l10n.clipSavedMessage);
  }

  /// Adds the words of a recording to the note and keeps the audio where it is.
  ///
  /// The clip is played out loud through the phone's own speaker, at the top of
  /// the media volume, and the recogniser hears it through the microphone: the
  /// route dictation already uses, which works on this phone. No audio is handed
  /// to the recogniser; it listens, exactly as it does when he speaks.
  ///
  /// Nothing here deletes the recording, and nothing can leave the row waiting:
  /// the transcriber always comes back with words or a reason, and a watchdog
  /// armed before the first await ends the row even when it does not.
  Future<void> _transcribeClip(Recording recording) async {
    if (_audioBusy) return;
    final id = recording.id;
    if (!await _ensureTranscribeSupport()) return;
    if (!mounted) return;
    final run = ++_transcribeRuns;
    _transcribing = true;
    setState(() {
      _audioBusy = true;
      _busyId = id;
      _audioHint = null;
      _rowNotes.remove(id);
      _status = _l10n.preparing;
      _statusIsError = false;
      _interim = '';
    });

    // Armed before the first await, so nothing below (the file lookup, the
    // decode, the recogniser) can leave the row on "Working…" without a reason.
    _transcribeWatchdog?.cancel();
    _transcribeWatchdog = Timer(_transcribeBudget(recording), () {
      // The run is over whatever the transcriber is still doing: stop the sound
      // and the microphone before the row is cleared.
      unawaited(_transcriber.cancel());
      _endTranscribe(
        run,
        id,
        '${_l10n.transcribeTimeout}$_kKept',
        isError: true,
        retryFor: recording,
      );
    });

    try {
      final path = await widget.controller.pathOf(recording);
      final problem = await widget.controller.fileProblem(recording, text: _problemText);
      if (!mounted || run != _transcribeRuns) return;
      if (problem != null) {
        _missing = <String>{..._missing, id};
        _endTranscribe(run, id, problem, isError: true, retryFor: recording);
        return;
      }
      // A clip that is still being written cannot be played, and dictation is
      // not a thing to talk over.
      if (_clipRecording) await _stopClip();
      if (_wantsListening) await _stopDictation();
      if (!mounted || run != _transcribeRuns) return;
      // One clip plays at a time: the ordinary player lets go of the file
      // before the transcribe player takes it.
      await _player.stop();
      await _transcribeOutLoud(recording, path, run);
    } catch (error) {
      if (!mounted || run != _transcribeRuns) return;
      _endTranscribe(
        run,
        id,
        '${_l10n.transcribeFailed('$error')}.$_kKept',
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

  /// Asks the phone whether it can read a recording, and says on the row when
  /// it cannot. False means the transcribe must not start.
  Future<bool> _ensureTranscribeSupport() async {
    final known = _transcribeSupport;
    if (known != null && known.available) return true;
    final support = await _transcriber.support();
    if (!mounted) return false;
    setState(() {
      _transcribeSupport = support;
      if (!support.available) _audioHint = support.message;
    });
    return support.available;
  }

  /// Said at the end of every failed transcribe.
  String get _kKept => ' ${_l10n.keptNote}';

  /// Ends a transcribe that could not finish, and says why on the row.
  void _endTranscribe(
    int run,
    String id,
    String message, {
    bool isError = false,
    Recording? retryFor,
  }) {
    if (run != _transcribeRuns) return;
    _transcribing = false;
    _transcribeWatchdog?.cancel();
    _transcribeWatchdog = null;
    _wantsListening = false;
    _restartTimer?.cancel();
    // The microphone is not part of reading a file, but a dictation that was
    // still closing must not keep it.
    unawaited(widget.speech.cancel());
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
    });
    // The row says what happened; the error line says it once, in the layout,
    // with the one action that can fix it.
    if (isError) {
      widget.onError?.call(
        _l10n.transcribeErrorLine,
        retryFor == null ? null : () => unawaited(_transcribeClip(retryFor)),
      );
    }
  }

  /// How long one transcribe may take: the clip is played at its own pace, so
  /// it needs about its own length, plus room for the recogniser to open, to
  /// settle after the sound stops, and to hand back its last words.
  static Duration _transcribeBudget(Recording recording) {
    final int ms = recording.durationMs <= 0 ? 60000 : recording.durationMs;
    final int budget = (ms * 1.5 + 90000).round().clamp(120000, 1200000).toInt();
    return Duration(milliseconds: budget);
  }

  /// The recogniser reports a kind and an English sentence. The sentence is a
  /// service detail; the kind is what the user can act on, in their language.
  String _problemMessage(SpeechProblem problem) {
    final l10n = _l10n;
    return switch (problem.kind) {
      SpeechProblemKind.unavailable => l10n.problemUnavailable,
      SpeechProblemKind.permission => l10n.problemPermission,
      SpeechProblemKind.network => l10n.problemNetwork,
      SpeechProblemKind.audio => l10n.problemAudio,
      SpeechProblemKind.busy => l10n.problemBusy,
      SpeechProblemKind.session => l10n.problemSession,
      SpeechProblemKind.language => l10n.problemLanguage,
      SpeechProblemKind.server => l10n.problemServer,
      SpeechProblemKind.silence => l10n.stoppedNothingHeard,
      SpeechProblemKind.other => l10n.problemOther,
    };
  }

  void _phase(String text) {
    if (!mounted) return;
    setState(() {
      _status = text;
      _statusIsError = false;
    });
  }

  /// Plays the recording out loud and lets the recogniser hear it, writing what
  /// it hears into the note. The words arrive one recogniser session at a time.
  Future<void> _transcribeOutLoud(
    Recording recording,
    String path,
    int run,
  ) async {
    _closeSegment();
    final result = await _transcriber.transcribe(
      path: path,
      expected: Duration(milliseconds: recording.durationMs),
      localeId: widget.controller.settings.localeId,
      cancelled: () => run != _transcribeRuns,
      onStatus: (String text) {
        if (!mounted || run != _transcribeRuns) return;
        _phase(text);
      },
      onWords: (String words) {
        if (!mounted || run != _transcribeRuns) return;
        _writeSegment(words);
        _closeSegment();
      },
    );
    if (!mounted || run != _transcribeRuns) return;

    if (!result.ok) {
      final reason = (result.error ?? 'Transcribing failed')
          .replaceFirst(RegExp(r'\.$'), '');
      final facts = result.facts.isEmpty ? '' : ' (${result.facts})';
      _endTranscribe(
        run,
        recording.id,
        '$reason.$facts$_kKept',
        isError: true,
        retryFor: recording,
      );
      return;
    }
    _endTranscribe(
      run,
      recording.id,
      _l10n.transcribedStatus,
    );
    widget.onMessage(_l10n.transcribedMessage);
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
      widget.onMessage(_l10n.noteEmpty);
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    widget.onMessage(_l10n.copied);
  }

  void _requestDelete() {
    setState(() => _confirmDeleteOpen = true);
  }

  Future<void> _deleteNow() async {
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
    // Dictation writes words and nothing else: no recorder runs beside the
    // recogniser, so a dictation never leaves a clip in the note. Only the
    // Record button keeps audio.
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
        _status = _l10n.listening;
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
        _status = _l10n.listening;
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
      // A pause is not a failure: keep listening until he stops.
      if (_transcribing) return;
      _silentRestarts++;
      if (_wantsListening && _silentRestarts <= 3) {
        _scheduleRestart();
      } else if (_wantsListening) {
        unawaited(_stopDictation(status: _l10n.stoppedNothingHeard));
      }
      return;
    }
    // A transcribe reads a file and never opens the recogniser, so a session
    // that was closing as it started must not be reported on the row.
    if (_transcribing) {
      _closeSegment();
      return;
    }
    unawaited(_stopDictation(status: _problemMessage(problem), isError: true));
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
        if (_confirmDeleteOpen) _deleteBar(colors),
        Container(height: 1, color: colors.line),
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
                          hintText: _l10n.editorTitleHint,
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
                          hintText: _l10n.editorBodyHint,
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
          canTranscribe: _transcribeSupport?.available ?? false,
          onRecord: () => unawaited(_startClip()),
          onStopRecording: () => unawaited(_stopClip()),
          onPlay: (recording) => unawaited(_togglePlayback(recording)),
          onTranscribe: (recording) => unawaited(_transcribeClip(recording)),
          onDelete: (recording) => unawaited(_deleteClip(recording)),
        ),
        ?widget.footer,
        _dock(colors, bodyDirection),
      ],
    );
  }

  Widget _topBar(AppColors colors) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.s8,
        Space.s8,
        Space.s8,
        Space.s4,
      ),
      child: Row(
        children: <Widget>[
          if (widget.onBack != null) ...<Widget>[
            AppIconButton(
              key: const ValueKey<String>('back-to-list'),
              icon: Icons.arrow_back_rounded,
              tooltip: _l10n.tooltipAllNotes,
              side: 38,
              onPressed: widget.onBack!,
            ),
            const SizedBox(width: Space.s12),
          ],
          SavedFlash(controller: widget.controller),
          const Spacer(),
          AppIconButton(
            key: const ValueKey<String>('move-note'),
            icon: widget.note.collectionId == null
                ? Icons.folder_outlined
                : Icons.folder_rounded,
            tooltip: _l10n.tooltipMove,
            side: 38,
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
            tooltip: widget.note.pinned ? _l10n.tooltipUnpin : _l10n.tooltipPin,
            side: 38,
            color: widget.note.pinned ? colors.signal : null,
            onPressed: () => widget.controller.togglePin(widget.note.id),
          ),
          AppIconButton(
            key: const ValueKey<String>('copy-note'),
            icon: Icons.copy_rounded,
            tooltip: _l10n.tooltipCopy,
            side: 38,
            onPressed: _copyNote,
          ),
          // A hairline stands between copying and destroying.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s4),
            child: Container(width: 1, height: 18, color: colors.line),
          ),
          AppIconButton(
            key: const ValueKey<String>('delete-note'),
            icon: Icons.delete_outline_rounded,
            tooltip: _l10n.tooltipDeleteNote,
            side: 38,
            color: colors.signal,
            onPressed: _requestDelete,
          ),
        ],
      ),
    );
  }

  /// The delete confirmation: a bar under the top bar, not a dialog. It names
  /// what will go, and only the filled key does it.
  Widget _deleteBar(AppColors colors) {
    final l10n = _l10n;
    return Container(
      decoration: BoxDecoration(
        color: colors.panelHi,
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(width: 2, color: colors.signal),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  Space.s12,
                  Space.s12,
                  Space.s8,
                  Space.s12,
                ),
                child: Text(
                  l10n.deleteNoteConfirm(widget.note.displayTitle, _clips.length),
                  style: AppText.previewBase.copyWith(
                    fontSize: 13,
                    color: colors.ink,
                  ),
                ),
              ),
            ),
            Center(
              child: _BarKey(
                label: l10n.cancel,
                onPressed: () => setState(() => _confirmDeleteOpen = false),
              ),
            ),
            const SizedBox(width: Space.s8),
            Center(
              child: _BarKey(
                label: l10n.delete,
                onPressed: () => unawaited(_deleteNow()),
                background: colors.signal,
                foreground: colors.onSignal,
              ),
            ),
            const SizedBox(width: Space.s12),
          ],
        ),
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
    final count = _body.text.trim().isEmpty
        ? 0
        : _body.text
            .trim()
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .length;
    final words = count == 0 ? '' : _l10n.wordCount(count);

    return Container(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.s16,
        Space.s12,
        Space.s16,
        Space.s12,
      ),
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
              const SizedBox(width: Space.s12),
              LanguageChip(
                localeId: widget.controller.settings.localeId,
                onTap: _pickLanguage,
              ),
              const Spacer(),
              if (words.isNotEmpty)
                Flexible(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Readout(
                      words,
                      style: AppText.metaBase.copyWith(color: colors.ink2),
                    ),
                  ),
                ),
            ],
          ),
          AnimatedSize(
            duration: Motion.state,
            alignment: Alignment.topCenter,
            child: _status == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: Space.s8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            _status!,
                            textDirection: detectDirection(
                              _status!,
                              fallback: direction,
                            ),
                            textAlign: TextAlign.start,
                            style: AppText.previewBase.copyWith(
                              fontSize: 12.5,
                              height: 1.4,
                              color: _statusIsError
                                  ? colors.signal
                                  : colors.ink2,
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

/// A key in the delete bar: hairline by default, filled for the one that acts.
class _BarKey extends StatelessWidget {
  const _BarKey({
    required this.label,
    required this.onPressed,
    this.background,
    this.foreground,
  });

  final String label;
  final VoidCallback onPressed;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final filled = background != null;
    return Material(
      color: background ?? Colors.transparent,
      borderRadius: BorderRadius.circular(Radii.key - 1),
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: Space.s12),
          alignment: Alignment.center,
          decoration: filled
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.key - 1),
                  border: Border.all(color: colors.line2),
                ),
          child: Text(
            label,
            style: AppText.metaBase.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: foreground ?? colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}


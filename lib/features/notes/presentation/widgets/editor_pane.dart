import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_result.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_player.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_recorder.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/clip_transcriber.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_transcription.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/core/utils/transcript.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/language_sheet.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/file_problem_text.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/recordings_panel.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor/delete_note_bar.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor/editor_top_bar.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor/interim_line.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor/editor_dock.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor/editor_clip_recorder.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor/recorder_text.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

part 'clips.dart';
part 'transcribe.dart';
part 'speech.dart';
part 'note_actions.dart';
part 'speech_callbacks.dart';
part 'transcribe_end.dart';
part 'lifecycle.dart';
part 'view.dart';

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
  final ClipRecorder? recorder;
  final ClipPlayer? player;
  final ClipTranscription? transcriber;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> with WidgetsBindingObserver {
  /// Runs [fn] through setState. Extension parts call this.
  void _refresh(VoidCallback fn) => setState(fn);
  late final TextEditingController _title =
      TextEditingController(text: widget.note.title);
  late final TextEditingController _body =
      TextEditingController(text: widget.note.body);
  final FocusNode _bodyFocus = FocusNode();
  final ValueNotifier<double> _level = ValueNotifier<double>(0);
  // Built on first use: a note with no audio must never touch the plugins,
  // which keeps the editor harmless in tests and on a phone with no mic.
  ClipPlayer? _playerInstance;
  ClipPlayer? _transcribePlayerInstance;
  ClipTranscription? _transcriberInstance;
  /// The take that is running, if one is. The editor only draws it.
  late EditorClipRecorder _clipRecorder;
  bool _clipRecorderReady = false;
  ClipPlayer get _player =>
      _playerInstance ??= widget.player ?? AudioPlayerService();
  /// The player a transcribe uses. It is a player of its own because it must
  /// ignore the audio focus the recogniser's service asks for when it opens the
  /// microphone; the ordinary player keeps obeying it, so a phone call still
  /// pauses a clip that is only being listened to by him.
  ClipPlayer get _transcribePlayer => _transcribePlayerInstance ??=
      AudioPlayerService(
        handleInterruptions: false,
        handleAudioSessionActivation: false,
      );
  ClipTranscription get _transcriber => _transcriberInstance ??=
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
  bool get _clipRecording => _clipRecorder.recording;
  Duration get _clipElapsed => _clipRecorder.elapsed;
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
    _lifecycleDidChangeDependencies();
  }
  @override
  void initState() {
    super.initState();
    _lifecycleInitState();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleDidChangeAppLifecycleState(state);
  }
  @override
  void dispose() {
    _lifecycleDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _buildView();
}

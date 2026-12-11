import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/notes_store.dart';
import 'state/notes_controller.dart';
import 'theme/app_tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Bounded: a session that never answers must not keep the app off the
  // screen, so the notes always come up.
  try {
    await _configureAudio().timeout(const Duration(seconds: 2));
  } catch (_) {}

  final controller = NotesController(store: FileNotesStore());
  await controller.load();

  // The native splash is a still frame of the same surface, so holding it for
  // a moment costs nothing and keeps the first paint honest: no spinner, no
  // progress bar, just the wordmark until the app is ready to show itself.
  await Future<void>.delayed(Motion.splash);

  runApp(VoiceNotesApp(controller: controller, showSplash: true));
}

/// One audio session for the whole app, set up before anything records or
/// plays.
///
/// The app records and plays in the same process, so the session has to say
/// what it wants: media usage so a clip comes out of the loudspeaker rather
/// than the earpiece, and a real focus request so playback takes the output
/// back from whatever held it while recording.
Future<void> _configureAudio() async {
  try {
    final session = await AudioSession.instance;
    await session.configure(
      const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.defaultToSpeaker,
        avAudioSessionMode: AVAudioSessionMode.spokenAudio,
        avAudioSessionRouteSharingPolicy:
            AVAudioSessionRouteSharingPolicy.defaultPolicy,
        avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
        androidWillPauseWhenDucked: true,
      ),
    );
  } catch (_) {
    // A phone that will not configure a session is not a reason to refuse to
    // start; playback reports its own failures on the row.
  }
}

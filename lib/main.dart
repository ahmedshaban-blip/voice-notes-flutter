import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/app/app.dart';
import 'package:voicenotesflutter/app/di/dependency_injection.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Bounded: a session that never answers must not keep the app off the
  // screen, so the notes always come up.
  try {
    await _configureAudio().timeout(const Duration(seconds: 2));
  } catch (_) {}

  // The graph is built in one place; main only asks for what it needs.
  await configureDependencies();
  final controller = getIt<NotesCubit>();
  await controller.load();

  // The native launch screen is the app's only splash. It stays up until this
  // frame is drawn, so there is nothing to hold and nothing to fade: the list
  // comes up as the launch screen goes away.
  runApp(VoiceNotesApp(controller: controller));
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

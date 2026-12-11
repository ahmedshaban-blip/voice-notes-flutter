import 'package:material_ui/material_ui.dart';

import 'l10n/generated/app_localizations.dart';
import 'screens/notes_page.dart';
import 'services/audio_service.dart';
import 'services/clip_transcriber.dart';
import 'services/speech_service.dart';
import 'state/notes_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/splash_screen.dart';

class VoiceNotesApp extends StatelessWidget {
  const VoiceNotesApp({
    super.key,
    required this.controller,
    this.speechService,
    this.recorder,
    this.player,
    this.transcriber,
    this.showSplash = false,
  });

  final NotesController controller;
  final SpeechService? speechService;
  final AudioRecorderService? recorder;
  final AudioPlayerService? player;
  final ClipTranscriber? transcriber;

  /// True in the real app: the designed splash holds for a moment over the
  /// list, then fades. Tests and wide layouts build the page directly.
  final bool showSplash;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final page = NotesPage(
          controller: controller,
          speechService: speechService,
          recorder: recorder,
          player: player,
          transcriber: transcriber,
        );
        return MaterialApp(
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: controller.themeMode,
          // No fixed locale: the app follows the language picked in Settings,
          // and follows the phone when the pick is "Phone language". The
          // direction follows the locale on its own.
          locale: controller.uiLocale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: showSplash ? SplashGate(child: page) : page,
        );
      },
    );
  }
}

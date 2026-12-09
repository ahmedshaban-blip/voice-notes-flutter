import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;

import 'screens/notes_page.dart';
import 'services/audio_service.dart';
import 'services/file_transcription_service.dart';
import 'services/speech_service.dart';
import 'state/notes_controller.dart';
import 'theme/app_theme.dart';

class VoiceNotesApp extends StatelessWidget {
  const VoiceNotesApp({
    super.key,
    required this.controller,
    this.speechService,
    this.recorder,
    this.player,
    this.transcriber,
  });

  final NotesController controller;
  final SpeechService? speechService;
  final AudioRecorderService? recorder;
  final AudioPlayerService? player;
  final FileTranscriptionService? transcriber;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'Voice Notes',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: controller.themeMode,
          // English chrome, with Arabic-aware Material widgets underneath.
          locale: const Locale('en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: NotesPage(
            controller: controller,
            speechService: speechService,
            recorder: recorder,
            player: player,
            transcriber: transcriber,
          ),
        );
      },
    );
  }
}

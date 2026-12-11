import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/presentation/pages/notes_page.dart';
import 'package:voicenotesflutter/features/recordings/data/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/data/clip_transcriber.dart';
import 'package:voicenotesflutter/features/dictation/data/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';

class VoiceNotesApp extends StatelessWidget {
  const VoiceNotesApp({
    super.key,
    required this.controller,
    this.speechService,
    this.recorder,
    this.player,
    this.transcriber,
  });

  final NotesCubit controller;
  final SpeechService? speechService;
  final AudioRecorderService? recorder;
  final AudioPlayerService? player;
  final ClipTranscriber? transcriber;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<NotesCubit>.value(
      value: controller,
      child: BlocBuilder<NotesCubit, NotesState>(
        builder: (context, state) {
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
            // No splash of our own: the native launch screen is the only one, so
            // the app goes straight from it into the list. A second splash drawn
            // by Flutter could only differ from the native frame by a pixel or
            // two, and that difference is the jump.
            home: page,
          );
        },
      ),
    );
  }
}

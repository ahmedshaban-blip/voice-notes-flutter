import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/app/router/app_router.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/clip_transcriber.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/theme/dark_theme.dart';
import 'package:voicenotesflutter/theme/light_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The application shell: the theme, the language, and the router.
///
/// The services are optional because a test or the screenshot harness builds
/// the shell with its own fakes; when they are absent the page makes its own,
/// exactly as it did before the router existed.
class VoiceNotesApp extends StatefulWidget {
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
  State<VoiceNotesApp> createState() => _VoiceNotesAppState();
}

class _VoiceNotesAppState extends State<VoiceNotesApp> {
  /// Built once. A router made inside `build` would be a new router on every
  /// rebuild, and a new router throws the screen away - the editor would lose
  /// what was typed into it the moment the theme or the language changed.
  late final GoRouter _router = buildRouter(
    controller: widget.controller,
    speechService: widget.speechService,
    recorder: widget.recorder,
    player: widget.player,
    transcriber: widget.transcriber,
  );

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return BlocProvider<NotesCubit>.value(
      value: controller,
      child: BlocBuilder<NotesCubit, NotesState>(
        builder: (context, state) {
          return MaterialApp.router(
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            debugShowCheckedModeBanner: false,
            theme: lightTheme(),
            darkTheme: darkTheme(),
            themeMode: controller.themeMode,
            // No fixed locale: the app follows the language picked in Settings,
            // and follows the phone when the pick is "Phone language". The
            // direction follows the locale on its own.
            locale: controller.uiLocale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            // No splash of our own: the native launch screen is the only one,
            // so the app goes straight from it into the list.
            routerConfig: _router,
          );
        },
      ),
    );
  }
}

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/app/router/app_routes.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/presentation/screens/notes_page.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/clip_transcriber.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';

/// The app's navigation, in one place.
///
/// The app has a single screen and modal sheets, so there is one route. It is
/// here rather than in `MaterialApp.home` so that a second screen is a route
/// and not a rewrite, and so that every entry point into a screen is visible in
/// one file. The services the page needs are passed in, exactly as before, so
/// nothing about how the page is built has changed.
GoRouter buildRouter({
  required NotesCubit controller,
  SpeechService? speechService,
  AudioRecorderService? recorder,
  AudioPlayerService? player,
  ClipTranscriber? transcriber,
}) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.home,
        builder: (BuildContext context, GoRouterState state) => NotesPage(
          controller: controller,
          speechService: speechService,
          recorder: recorder,
          player: player,
          transcriber: transcriber,
        ),
      ),
    ],
  );
}

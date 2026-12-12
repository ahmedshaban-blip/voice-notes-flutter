import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/app/router/app_routes.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/presentation/screens/notes_page.dart';
import 'package:voicenotesflutter/features/backup/domain/repositories/backup_repository.dart';
import 'package:voicenotesflutter/features/dictation/domain/services/speech_engine.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_player.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_recorder.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_transcription.dart';

/// The app's navigation, in one place.
///
/// The app has a single screen and modal sheets, so there is one route. It is
/// here rather than in `MaterialApp.home` so that a second screen is a route
/// and not a rewrite, and so that every entry point into a screen is visible in
/// one file. The services the page needs are passed in, exactly as before, so
/// nothing about how the page is built has changed.
GoRouter buildRouter({
  required NotesCubit controller,
  required SpeechEngine speechService,
  required BackupRepository backupService,
  ClipRecorder? recorder,
  ClipPlayer? player,
  ClipTranscription? transcriber,
}) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.home,
        builder: (BuildContext context, GoRouterState state) => NotesPage(
          controller: controller,
          speechService: speechService,
          backupService: backupService,
          recorder: recorder,
          player: player,
          transcriber: transcriber,
        ),
      ),
    ],
  );
}

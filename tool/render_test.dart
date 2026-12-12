// Renders the list screen to PNG so the layout can be looked at, not guessed.
// Run with: flutter test tool/render_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/app/app.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';

Future<void> _loadFonts() async {
  final arabic = FontLoader('IBMPlexArabic');
  for (final f in <String>[
    'IBMPlexSansArabic-Regular.ttf',
    'IBMPlexSansArabic-Medium.ttf',
    'IBMPlexSansArabic-SemiBold.ttf',
    'IBMPlexSansArabic-Bold.ttf',
  ]) {
    arabic.addFont(rootBundle.load('assets/fonts/$f'));
  }
  await arabic.load();

  final mono = FontLoader('IBMPlexMono');
  for (final f in <String>[
    'IBMPlexMono-Regular.ttf',
    'IBMPlexMono-Medium.ttf',
  ]) {
    mono.addFont(rootBundle.load('assets/fonts/$f'));
  }
  await mono.load();
}

Note _note(
  String id,
  String title,
  String body, {
  bool pinned = false,
  String? collectionId,
  required DateTime updated,
}) => Note(
  id: id,
  title: title,
  body: body,
  pinned: pinned,
  collectionId: collectionId,
  created: updated,
  updated: updated,
);

void main() {
  testWidgets('render the list', (tester) async {
    await _loadFonts();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 9, 41);
    final yesterday = today.subtract(const Duration(days: 1));

    for (final variant in _variants) {
      final controller = NotesCubit(
        store: MemoryNotesRepository(),
        recordingsRepository: MemoryRecordingsRepository(),
      );
      await controller.load();
      final work = controller.createCollection('Work');
      final ideas = controller.createCollection('Ideas');
      controller.importDocument(
        NotesDocument(
          notes: NotesDocumentSeed.build(work, ideas, today, yesterday),
        ),
      );
      controller.setThemeMode(variant.$2);
      controller.setUiLanguage(variant.$3);
      for (var i = 0; i < 2; i++) {
        await controller.addRecording(
          Recording(
            id: 'r$i',
            noteId: 'n1',
            fileName: 'a$i.m4a',
            durationMs: 14000,
            created: today,
            source: RecordingSource.standalone,
          ),
        );
      }

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: VoiceNotesApp(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('tool/out/${variant.$1}.png');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('wrote ${file.path} ${image.width}x${image.height}');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      controller.close();
    }
  });
}

const List<(String, ThemeMode, String)> _variants =
    <(String, ThemeMode, String)>[
      ('en-light', ThemeMode.light, 'en'),
      ('ar-dark', ThemeMode.dark, 'ar'),
      ('en-dark', ThemeMode.dark, 'en'),
      ('ar-light', ThemeMode.light, 'ar'),
    ];

/// The seed notes, kept out of the test body.
abstract final class NotesDocumentSeed {
  static List<Note> build(
    Collection work,
    Collection ideas,
    DateTime today,
    DateTime yesterday,
  ) => <Note>[
    _note(
      'n1',
      'Ideas for the app',
      'The voice clip should be a moving bar like the cassette, so you know exactly where you are.',
      pinned: true,
      collectionId: ideas.id,
      updated: today,
    ),
    _note(
      'n2',
      "This week's plan",
      'Design meeting Tuesday 11:00, then I review the Android build with Mahmoud before sending the APK.',
      pinned: true,
      collectionId: work.id,
      updated: DateTime(today.year, today.month, today.day, 9, 12),
    ),
    _note(
      'n3',
      'Call with Yasmine',
      'She wants the Arabic version first, before English, and the editor font needs to be a bit larger.',
      collectionId: work.id,
      updated: yesterday,
    ),
    _note(
      'n4',
      'Groceries',
      'Coffee, milk, bread, Type-C charger',
      updated: DateTime(today.year, today.month, today.day - 1),
    ),
    _note(
      'n5',
      'Hospital notes',
      'Blood test and x-ray, follow-up in 18 days.',
      updated: DateTime(today.year, today.month, today.day - 2),
    ),
  ];
}

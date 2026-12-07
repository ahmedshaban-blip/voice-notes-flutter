import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/notes_store.dart';
import 'state/notes_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final controller = NotesController(store: FileNotesStore());
  await controller.load();

  runApp(VoiceNotesApp(controller: controller));
}

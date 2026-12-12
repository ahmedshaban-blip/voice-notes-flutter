import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/app/app.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/data/repositories/notes_repository_impl.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';

/// The launch is one surface: the native launch screen hands over to the list
/// itself, so the frame the app draws on the way in has to be the list, laid
/// out where it stays. Nothing may come up in a corner and then move, and
/// nothing may be painted outside the screen, in either direction.
void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.implicitView!.physicalSize = const Size(
      1080,
      2340,
    );
    binding.platformDispatcher.implicitView!.devicePixelRatio = 2.625;
  });

  for (final language in <String>['en', 'ar']) {
    testWidgets('the first frame is the list, inside the screen ($language)', (
      tester,
    ) async {
      final controller = NotesCubit(
        store: MemoryNotesRepository(),
        recordingsRepository: MemoryRecordingsRepository(),
      );
      await controller.load();
      controller.setUiLanguage(language);
      addTearDown(controller.close);

      await tester.pumpWidget(VoiceNotesApp(controller: controller));
      // One frame, no settle: this is exactly what the launch screen reveals.
      await tester.pump();

      expect(tester.takeException(), isNull);

      final view = tester.view;
      final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
      final outside = <String>[];
      for (final element in find.byType(Text).evaluate()) {
        final box = element.renderObject;
        if (box is! RenderBox || !box.hasSize) continue;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        if (rect.left < -0.5 ||
            rect.top < -0.5 ||
            rect.right > screen.right + 0.5 ||
            rect.bottom > screen.bottom + 0.5) {
          outside.add('"${(element.widget as Text).data}" at $rect');
        }
      }
      expect(outside, isEmpty);

      // The app's own title is the list header at the top of the page, never a
      // line near a corner at the bottom: it is drawn once, and it is the
      // header.
      final titleText = 'Quvlox Notes';
      expect(find.text(titleText), findsOneWidget);
      final title = tester.getRect(find.text(titleText));
      expect(title.top, lessThan(screen.height / 3));
      expect(title.left, greaterThanOrEqualTo(screen.left));
      expect(title.right, lessThanOrEqualTo(screen.right));
    });
  }
}

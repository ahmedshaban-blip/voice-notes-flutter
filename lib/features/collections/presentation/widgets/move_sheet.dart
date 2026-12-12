import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/sheet_action.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_values.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_name_dialog.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

Future<void> showMoveSheet(
  BuildContext context, {
  required NotesCubit controller,
  required Note note,
}) async {
  final colors = AppColors.of(context);
  final l10n = AppLocalizations.of(context);
  final choice = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    backgroundColor: colors.bg,
    builder: (sheetContext) => BlocBuilder<NotesCubit, NotesState>(
      builder: (context, _) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              Space.gutter,
              Space.s12,
              Space.gutter,
              Space.s16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.line2,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: Space.s20),
                Text(
                  l10n.moveToCollection,
                  style: AppText.display.copyWith(
                    fontSize: AppTypeSize.s20,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: Space.s12),
                SheetAction(
                  icon: Icons.folder_off_outlined,
                  label: l10n.noCollection,
                  trailing: note.collectionId == null
                      ? Icon(Icons.check_rounded, size: 18, color: colors.ink)
                      : null,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(collectionNoneValue),
                ),
                for (final collection in controller.collections)
                  SheetAction(
                    icon: Icons.folder_outlined,
                    label: collection.name,
                    trailing: note.collectionId == collection.id
                        ? Icon(Icons.check_rounded, size: 18, color: colors.ink)
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(collection.id),
                  ),
                SheetAction(
                  icon: Icons.create_new_folder_outlined,
                  label: l10n.newCollectionEllipsis,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(collectionNewValue),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  if (choice == null || !context.mounted) return;
  if (choice == collectionNoneValue) {
    controller.moveNoteToCollection(note.id, null);
    return;
  }
  if (choice == collectionNewValue) {
    final name = await showCollectionNameDialog(
      context,
      title: l10n.newCollection,
      confirmLabel: l10n.create,
    );
    if (name == null || !context.mounted) return;
    final created = controller.createCollection(name);
    controller.moveNoteToCollection(note.id, created.id);
    return;
  }
  controller.moveNoteToCollection(note.id, choice);
}

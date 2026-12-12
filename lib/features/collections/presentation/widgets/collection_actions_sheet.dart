import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/filled_key.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/sheet_action.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_name_dialog.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// Rename or delete the collection. Deleting never touches the notes.
Future<void> showCollectionActions(
  BuildContext context, {
  required NotesCubit controller,
  required Collection collection,
}) async {
  final colors = AppColors.of(context);
  final l10n = AppLocalizations.of(context);
  final action = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    backgroundColor: colors.bg,
    builder: (sheetContext) => SafeArea(
      top: false,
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
              collection.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: detectDirection(
                collection.name,
                fallback: Directionality.of(context),
              ),
              style: AppText.display.copyWith(
                fontSize: AppTypeSize.s20,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: Space.s4),
            Text(
              l10n.notesCount(
                controller.countFor(CollectionView.collection(collection.id)),
              ),
              style: AppText.metaBase.copyWith(color: colors.ink3),
            ),
            const SizedBox(height: Space.s12),
            SheetAction(
              icon: Icons.drive_file_rename_outline_rounded,
              label: l10n.rename,
              onTap: () => Navigator.of(sheetContext).pop('rename'),
            ),
            SheetAction(
              icon: Icons.folder_delete_outlined,
              label: l10n.deleteCollection,
              color: colors.signalInk,
              onTap: () => Navigator.of(sheetContext).pop('delete'),
            ),
          ],
        ),
      ),
    ),
  );

  if (action == null || !context.mounted) return;

  if (action == 'rename') {
    final name = await showCollectionNameDialog(
      context,
      title: l10n.renameCollectionTitle,
      confirmLabel: l10n.save,
      initial: collection.name,
    );
    if (name != null) controller.renameCollection(collection.id, name);
    return;
  }

  if (!context.mounted) return;
  final count = controller.countFor(CollectionView.collection(collection.id));
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.bg,
      title: Text(
        l10n.deleteCollectionTitle(collection.name),
        style: AppText.display.copyWith(
          fontSize: AppTypeSize.s20,
          color: colors.ink,
        ),
      ),
      content: Text(
        count == 0
            ? l10n.deleteCollectionEmptyBody
            : l10n.deleteCollectionCountBody(count),
        style: AppText.previewBase.copyWith(color: colors.ink2),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            l10n.cancel,
            style: AppText.metaBase.copyWith(
              fontSize: AppTypeSize.s13_5,
              fontWeight: FontWeight.w600,
              color: colors.ink2,
            ),
          ),
        ),
        FilledKey(
          label: l10n.deleteCollection,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          background: colors.signal,
          foreground: colors.onSignal,
        ),
      ],
    ),
  );
  if (confirmed == true) controller.deleteCollection(collection.id);
}

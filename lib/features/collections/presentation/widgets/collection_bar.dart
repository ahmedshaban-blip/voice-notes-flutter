import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/core/widgets/app_icon_button.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';

/// The collection selector: a channel strip of labels with mono counts. The
/// open one carries a 2px accent rule sitting on the hairline, and the strip
/// stops at the edge of the screen instead of drawing a box around itself.
class CollectionBar extends StatelessWidget {
  const CollectionBar({
    super.key,
    required this.controller,
    required this.onCreateCollection,
  });

  final NotesCubit controller;
  final VoidCallback onCreateCollection;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final view = controller.view;

    return Container(
      height: 47,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsetsDirectional.only(
                start: Space.gutter,
                end: Space.s8,
              ),
              children: <Widget>[
                _Channel(
                  key: const ValueKey<String>('view-all'),
                  label: l10n.allLabel,
                  count: controller.countFor(const CollectionView.all()),
                  selected: view.isAll,
                  onTap: () => controller.openView(const CollectionView.all()),
                ),
                for (final collection in controller.collections)
                  _Channel(
                    key: ValueKey<String>('view-${collection.id}'),
                    label: collection.name,
                    count: controller.countFor(
                      CollectionView.collection(collection.id),
                    ),
                    selected: view.collectionId == collection.id,
                    onTap: () => controller.openView(
                      CollectionView.collection(collection.id),
                    ),
                    onLongPress: () => showCollectionActions(
                      context,
                      controller: controller,
                      collection: collection,
                    ),
                  ),
                if (controller.collections.isNotEmpty &&
                    (controller.unfiledCount > 0 ||
                        view.scope == CollectionScope.unfiled))
                  _Channel(
                    key: const ValueKey<String>('view-unfiled'),
                    label: l10n.noCollection,
                    count: controller.unfiledCount,
                    selected: view.scope == CollectionScope.unfiled,
                    onTap: () =>
                        controller.openView(const CollectionView.unfiled()),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: Space.s12),
            child: AppIconButton(
              key: const ValueKey<String>('new-collection'),
              icon: Icons.create_new_folder_outlined,
              tooltip: l10n.newCollectionTooltip,
              size: 17,
              onPressed: onCreateCollection,
            ),
          ),
        ],
      ),
    );
  }
}

class _Channel extends StatelessWidget {
  const _Channel({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final direction = detectDirection(
      label,
      fallback: Directionality.of(context),
    );

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: Space.s20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: direction,
                      style: AppText.previewBase.copyWith(
                        fontSize: 14.5,
                        height: 1.4,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? colors.ink : colors.ink2,
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s8),
                  Readout(
                    '$count',
                    style: AppText.micro(context).copyWith(
                      color: selected ? colors.ink2 : colors.ink3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s8),
            Container(
              height: 2,
              color: selected ? colors.signal : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a collection name. Returns null when cancelled.
Future<String?> showCollectionNameDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initial = '',
}) {
  final colors = AppColors.of(context);
  final l10n = AppLocalizations.of(context);
  var typed = initial;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      void submit() {
        final name = typed.trim();
        if (name.isEmpty) return;
        Navigator.of(dialogContext).pop(name);
      }

      return AlertDialog(
        backgroundColor: colors.panel,
        title: Text(
          title,
          style: AppText.h1.copyWith(fontSize: 17, color: colors.ink),
        ),
        content: TextFormField(
          key: const ValueKey<String>('collection-name-field'),
          initialValue: initial,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onChanged: (value) => typed = value,
          onFieldSubmitted: (_) => submit(),
          textDirection: detectDirection(
            initial,
            fallback: Directionality.of(context),
          ),
          cursorColor: colors.signal,
          style: AppText.previewBase.copyWith(
            fontSize: 15,
            height: 1.4,
            color: colors.ink,
          ),
          decoration: InputDecoration(
            hintText: l10n.nameHint,
            hintStyle: AppText.previewBase.copyWith(
              fontSize: 15,
              height: 1.4,
              color: colors.ink3,
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              l10n.cancel,
              style: AppText.metaBase.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colors.ink2,
              ),
            ),
          ),
          _FilledKey(
            label: confirmLabel,
            onPressed: submit,
            background: colors.ink,
            foreground: colors.bg,
          ),
        ],
      );
    },
  );
}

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
    backgroundColor: colors.panel,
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
              child: Container(width: 32, height: 2, color: colors.line2),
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
              style: AppText.h1.copyWith(fontSize: 17, color: colors.ink),
            ),
            const SizedBox(height: Space.s4),
            Text(
              l10n.notesCount(
                controller.countFor(CollectionView.collection(collection.id)),
              ),
              style: AppText.metaBase.copyWith(color: colors.ink3),
            ),
            const SizedBox(height: Space.s12),
            _Action(
              icon: Icons.drive_file_rename_outline_rounded,
              label: l10n.rename,
              onTap: () => Navigator.of(sheetContext).pop('rename'),
            ),
            _Action(
              icon: Icons.folder_delete_outlined,
              label: l10n.deleteCollection,
              color: colors.signal,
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
      backgroundColor: colors.panel,
      title: Text(
        l10n.deleteCollectionTitle(collection.name),
        style: AppText.h1.copyWith(fontSize: 17, color: colors.ink),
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
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colors.ink2,
            ),
          ),
        ),
        _FilledKey(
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

/// Moves one note into a collection, out of every collection, or into a new one.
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
    backgroundColor: colors.panel,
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
                  child: Container(width: 32, height: 2, color: colors.line2),
                ),
                const SizedBox(height: Space.s20),
                Text(
                  l10n.moveToCollection,
                  style: AppText.h1.copyWith(fontSize: 17, color: colors.ink),
                ),
                const SizedBox(height: Space.s12),
                _Action(
                  icon: Icons.folder_off_outlined,
                  label: l10n.noCollection,
                  trailing: note.collectionId == null
                      ? Icon(Icons.check_rounded, size: 18, color: colors.ink)
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(_kNone),
                ),
                for (final collection in controller.collections)
                  _Action(
                    icon: Icons.folder_outlined,
                    label: collection.name,
                    trailing: note.collectionId == collection.id
                        ? Icon(Icons.check_rounded, size: 18, color: colors.ink)
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(collection.id),
                  ),
                _Action(
                  icon: Icons.create_new_folder_outlined,
                  label: l10n.newCollectionEllipsis,
                  onTap: () => Navigator.of(sheetContext).pop(_kNew),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  if (choice == null || !context.mounted) return;
  if (choice == _kNone) {
    controller.moveNoteToCollection(note.id, null);
    return;
  }
  if (choice == _kNew) {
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

const String _kNone = '__none__';
const String _kNew = '__new__';

class _FilledKey extends StatelessWidget {
  const _FilledKey({
    required this.label,
    required this.onPressed,
    required this.background,
    required this.foreground,
  });

  final String label;
  final VoidCallback onPressed;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(Radii.key - 1),
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: Space.s16),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppText.metaBase.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final tint = color ?? colors.ink;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: tint),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: detectDirection(
                  label,
                  fallback: Directionality.of(context),
                ),
                style: AppText.metaBase.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: tint,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

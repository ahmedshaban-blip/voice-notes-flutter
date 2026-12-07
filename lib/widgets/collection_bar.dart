import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../models/note.dart';
import '../state/notes_controller.dart';
import '../theme/app_theme.dart';
import '../utils/text_utils.dart';
import 'app_icon_button.dart';

/// The row of folders above the list: All notes, every collection, and the
/// notes that sit in none. Long-press a collection to rename or delete it.
class CollectionBar extends StatelessWidget {
  const CollectionBar({
    super.key,
    required this.controller,
    required this.onCreateCollection,
  });

  final NotesController controller;
  final VoidCallback onCreateCollection;

  @override
  Widget build(BuildContext context) {
    final view = controller.view;

    final colors = AppColors.of(context);

    return SizedBox(
      height: 44,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Stack(
              children: <Widget>[
                ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: 16, right: 44),
                  children: <Widget>[
                    _Chip(
                      key: const ValueKey<String>('view-all'),
                      label: 'All notes',
                      count: controller.countFor(const CollectionView.all()),
                      selected: view.isAll,
                      onTap: () =>
                          controller.openView(const CollectionView.all()),
                    ),
                    for (final collection in controller.collections)
                      _Chip(
                        key: ValueKey<String>('view-${collection.id}'),
                        label: collection.name,
                        count: controller.countFor(
                          CollectionView.collection(collection.id),
                        ),
                        selected: view.collectionId == collection.id,
                        rtl:
                            detectDirection(collection.name) ==
                            TextDirection.rtl,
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
                      _Chip(
                        key: const ValueKey<String>('view-unfiled'),
                        label: 'No collection',
                        count: controller.unfiledCount,
                        selected: view.scope == CollectionScope.unfiled,
                        onTap: () =>
                            controller.openView(const CollectionView.unfiled()),
                      ),
                  ],
                ),
                // Fades the last chip instead of cutting it, so the row reads
                // as something you can scroll.
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: 28,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: <Color>[
                            colors.paper.withValues(alpha: 0),
                            colors.paper,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: AppIconButton(
              key: const ValueKey<String>('new-collection'),
              icon: Icons.create_new_folder_outlined,
              tooltip: 'New collection  ·  مجموعة جديدة',
              size: 18,
              onPressed: onCreateCollection,
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.rtl = false,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
      child: Material(
        color: selected ? colors.accentWash : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? colors.accent.withValues(alpha: 0.45)
                    : colors.line,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    style: AppText.label(colors).copyWith(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? colors.accent : colors.inkMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: AppText.meta(
                    colors,
                  ).copyWith(color: selected ? colors.accent : colors.inkFaint),
                ),
              ],
            ),
          ),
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
        backgroundColor: colors.surface,
        title: Text(
          title,
          style: AppText.headline(colors).copyWith(fontSize: 18),
        ),
        content: TextFormField(
          key: const ValueKey<String>('collection-name-field'),
          initialValue: initial,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onChanged: (value) => typed = value,
          onFieldSubmitted: (_) => submit(),
          textDirection: detectDirection(initial),
          cursorColor: colors.accent,
          style: AppText.body(colors).copyWith(fontSize: 15),
          decoration: InputDecoration(
            hintText: 'Name  ·  الاسم',
            hintStyle: AppText.body(colors)
                .copyWith(fontSize: 15, color: colors.inkFaint),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              'Cancel',
              style: AppText.button(colors).copyWith(color: colors.inkMuted),
            ),
          ),
          FilledButton(
            onPressed: submit,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: colors.accentInk,
            ),
            child: Text(
              confirmLabel,
              style: AppText.button(colors).copyWith(color: colors.accentInk),
            ),
          ),
        ],
      );
    },
  );
}

/// Rename or delete the collection. Deleting never touches the notes.
Future<void> showCollectionActions(
  BuildContext context, {
  required NotesController controller,
  required Collection collection,
}) async {
  final colors = AppColors.of(context);
  final action = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    backgroundColor: colors.surface,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              collection.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: detectDirection(collection.name),
              style: AppText.headline(colors).copyWith(fontSize: 17),
            ),
            const SizedBox(height: 4),
            Text(
              '${controller.countFor(CollectionView.collection(collection.id))} notes',
              style: AppText.meta(colors),
            ),
            const SizedBox(height: 12),
            _Action(
              icon: Icons.drive_file_rename_outline_rounded,
              label: 'Rename  ·  إعادة تسمية',
              onTap: () => Navigator.of(sheetContext).pop('rename'),
            ),
            _Action(
              icon: Icons.folder_delete_outlined,
              label: 'Delete collection  ·  حذف المجموعة',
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
      title: 'Rename collection',
      confirmLabel: 'Save',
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
      backgroundColor: colors.surface,
      title: Text(
        'Delete "${collection.name}"?',
        style: AppText.headline(colors).copyWith(fontSize: 18),
      ),
      content: Text(
        count == 0
            ? 'The collection is empty. Nothing else changes.'
            : 'Its $count ${count == 1 ? 'note stays' : 'notes stay'} and move to No collection. No note is deleted.',
        style: AppText.preview(colors).copyWith(fontSize: 14),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'Cancel',
            style: AppText.button(colors).copyWith(color: colors.inkMuted),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: colors.signal,
            foregroundColor: colors.signalInk,
          ),
          child: Text(
            'Delete collection',
            style: AppText.button(colors).copyWith(color: colors.signalInk),
          ),
        ),
      ],
    ),
  );
  if (confirmed == true) controller.deleteCollection(collection.id);
}

/// Moves one note into a collection, out of every collection, or into a new one.
Future<void> showMoveSheet(
  BuildContext context, {
  required NotesController controller,
  required Note note,
}) async {
  final colors = AppColors.of(context);
  final choice = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    backgroundColor: colors.surface,
    builder: (sheetContext) => AnimatedBuilder(
      animation: controller,
      builder: (context, _) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Move to collection',
                  style: AppText.headline(colors).copyWith(fontSize: 17),
                ),
                const SizedBox(height: 4),
                Text('نقل إلى مجموعة', style: AppText.meta(colors)),
                const SizedBox(height: 10),
                _Action(
                  icon: Icons.folder_off_outlined,
                  label: 'No collection',
                  trailing: note.collectionId == null
                      ? Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: colors.accent,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(_kNone),
                ),
                for (final collection in controller.collections)
                  _Action(
                    icon: Icons.folder_outlined,
                    label: collection.name,
                    trailing: note.collectionId == collection.id
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: colors.accent,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(collection.id),
                  ),
                _Action(
                  icon: Icons.create_new_folder_outlined,
                  label: 'New collection…  ·  مجموعة جديدة',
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
      title: 'New collection',
      confirmLabel: 'Create',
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
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 19, color: tint),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label(colors).copyWith(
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

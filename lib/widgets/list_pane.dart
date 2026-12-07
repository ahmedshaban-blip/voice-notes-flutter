import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../models/note.dart';
import '../state/notes_controller.dart';
import '../theme/app_theme.dart';
import '../utils/text_utils.dart';
import 'app_icon_button.dart';
import 'collection_bar.dart';
import 'empty_states.dart';
import 'note_search_field.dart';
import 'note_tile.dart';

class NotesListPane extends StatefulWidget {
  const NotesListPane({
    super.key,
    required this.controller,
    required this.onCreate,
    required this.onOpenSettings,
  });

  final NotesController controller;
  final VoidCallback onCreate;
  final VoidCallback onOpenSettings;

  @override
  State<NotesListPane> createState() => _NotesListPaneState();
}

class _NotesListPaneState extends State<NotesListPane> {
  late final TextEditingController _search =
      TextEditingController(text: widget.controller.query);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _newCollection() async {
    final name = await showCollectionNameDialog(
      context,
      title: 'New collection',
      confirmLabel: 'Create',
    );
    if (name == null || !mounted) return;
    final collection = widget.controller.createCollection(name);
    widget.controller.openView(CollectionView.collection(collection.id));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final controller = widget.controller;
    final notes = controller.visibleNotes;
    final searching = controller.query.trim().isNotEmpty;
    final open = controller.openCollection;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 10, 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _title(controller),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: open == null
                          ? TextDirection.ltr
                          : detectDirection(open.name),
                      style: AppText.brand(colors),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      countLabel(controller.countFor(controller.view)),
                      style: AppText.meta(colors),
                    ),
                  ],
                ),
              ),
              if (open != null)
                AppIconButton(
                  key: const ValueKey<String>('collection-menu'),
                  icon: Icons.more_vert_rounded,
                  tooltip: 'Rename or delete this collection',
                  onPressed: () => showCollectionActions(
                    context,
                    controller: controller,
                    collection: open,
                  ),
                ),
              AppIconButton(
                key: const ValueKey<String>('new-note'),
                icon: Icons.add_rounded,
                tooltip: 'New note',
                onPressed: widget.onCreate,
                filled: true,
              ),
              const SizedBox(width: 4),
              AppIconButton(
                key: const ValueKey<String>('open-settings'),
                icon: Icons.more_horiz_rounded,
                tooltip: 'Settings',
                onPressed: widget.onOpenSettings,
              ),
            ],
          ),
        ),
        CollectionBar(
          controller: controller,
          onCreateCollection: _newCollection,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: NoteSearchField(
            controller: _search,
            onChanged: controller.setQuery,
          ),
        ),
        Expanded(
          child: notes.isEmpty
              ? _empty(controller, searching)
              : ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: _sections(notes, searching),
                ),
        ),
      ],
    );
  }

  String _title(NotesController controller) {
    switch (controller.view.scope) {
      case CollectionScope.all:
        return 'Voice Notes';
      case CollectionScope.unfiled:
        return 'No collection';
      case CollectionScope.collection:
        return controller.openCollection?.name ?? 'Voice Notes';
    }
  }

  Widget _empty(NotesController controller, bool searching) {
    if (searching) {
      return NoSearchResults(
        query: controller.query.trim(),
        onClear: () {
          _search.clear();
          controller.setQuery('');
        },
      );
    }
    if (controller.view.scope == CollectionScope.collection) {
      return EmptyCollection(
        name: controller.openCollection?.name ?? 'this collection',
        onCreate: widget.onCreate,
      );
    }
    if (controller.view.scope == CollectionScope.unfiled) {
      return EmptyUnfiled();
    }
    return EmptyNotesList(onCreate: widget.onCreate);
  }

  List<Widget> _sections(List<Note> notes, bool searching) {
    final pinned = notes.where((note) => note.pinned).toList(growable: false);
    final rest = notes.where((note) => !note.pinned).toList(growable: false);
    final children = <Widget>[];

    if (pinned.isNotEmpty) {
      children.add(_SectionLabel(searching ? 'Pinned results' : 'Pinned'));
      children.addAll(_tiles(pinned));
    }
    if (rest.isNotEmpty) {
      final label = searching
          ? (pinned.isEmpty ? 'Results' : 'Other results')
          : (pinned.isEmpty ? 'All notes' : 'Notes');
      children.add(_SectionLabel(label));
      children.addAll(_tiles(rest));
    }
    return children;
  }

  List<Widget> _tiles(List<Note> notes) {
    final controller = widget.controller;
    final showCollection = controller.view.isAll;
    return <Widget>[
      for (var index = 0; index < notes.length; index++)
        NoteTile(
          note: notes[index],
          selected: controller.selectedNote?.id == notes[index].id,
          collectionLabel: showCollection && notes[index].collectionId != null
              ? controller.collectionName(notes[index].collectionId)
              : null,
          onTap: () => controller.select(notes[index].id),
          showDivider: index != notes.length - 1,
        ),
    ];
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
      child: Row(
        children: <Widget>[
          Text(label.toUpperCase(), style: AppText.section(colors)),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: colors.line)),
        ],
      ),
    );
  }
}

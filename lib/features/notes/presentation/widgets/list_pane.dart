import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_bar.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/empty_states.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/note_search_field.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/note_tile.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/list_header.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/section_label.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_name_dialog.dart';

class NotesListPane extends StatefulWidget {
  const NotesListPane({
    super.key,
    required this.controller,
    required this.onCreate,
    required this.onOpenSettings,
  });

  final NotesCubit controller;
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
    final l10n = AppLocalizations.of(context);
    final name = await showCollectionNameDialog(
      context,
      title: l10n.newCollection,
      confirmLabel: l10n.create,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ListHeader(
          cubit: controller,
          onCreate: widget.onCreate,
          onOpenSettings: widget.onOpenSettings,
        ),
        Container(height: 1, color: colors.line),
        CollectionBar(
          controller: controller,
          onCreateCollection: _newCollection,
        ),
        NoteSearchField(
          controller: _search,
          onChanged: controller.setQuery,
        ),
        Expanded(
          child: notes.isEmpty
              ? _empty(controller, searching)
              : ListView(
                  padding: const EdgeInsets.only(bottom: 14),
                  children: _sections(context, notes, searching),
                ),
        ),
      ],
    );
  }

  Widget _empty(NotesCubit controller, bool searching) {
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
        name: controller.openCollection?.name ??
            AppLocalizations.of(context).noCollection,
        onCreate: widget.onCreate,
      );
    }
    if (controller.view.scope == CollectionScope.unfiled) {
      return const EmptyUnfiled();
    }
    return EmptyNotesList(onCreate: widget.onCreate);
  }

  List<Widget> _sections(
    BuildContext context,
    List<Note> notes,
    bool searching,
  ) {
    final l10n = AppLocalizations.of(context);
    final pinned = notes.where((note) => note.pinned).toList(growable: false);
    final rest = notes.where((note) => !note.pinned).toList(growable: false);
    final children = <Widget>[];

    if (pinned.isNotEmpty) {
      children.add(
        SectionLabel(searching ? l10n.sectionPinnedResults : l10n.sectionPinned),
      );
      children.addAll(_tiles(pinned));
    }
    if (rest.isNotEmpty) {
      final label = searching
          ? (pinned.isEmpty ? l10n.sectionResults : l10n.sectionOtherResults)
          : (pinned.isEmpty ? l10n.sectionAllNotes : l10n.sectionNotes);
      children.add(SectionLabel(label));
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
          clipCount: controller.recordingsFor(notes[index].id).length,
          onTap: () => controller.select(notes[index].id),
          showDivider: index != notes.length - 1,
        ),
    ];
  }
}

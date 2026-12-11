import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/presentation/controllers/notes_controller.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/core/widgets/app_icon_button.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_bar.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/empty_states.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/note_search_field.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/note_tile.dart';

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
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final notes = controller.visibleNotes;
    final searching = controller.query.trim().isNotEmpty;
    final open = controller.openCollection;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _header(context, colors, l10n, controller, open),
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

  Widget _header(
    BuildContext context,
    AppColors colors,
    AppLocalizations l10n,
    NotesController controller,
    Collection? open,
  ) {
    final title = _title(l10n, controller);
    final direction = open == null
        ? Directionality.of(context)
        : detectDirection(open.name, fallback: Directionality.of(context));

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.gutter,
        Space.s16,
        Space.s12,
        Space.s12,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: direction,
                  style: AppText.h1.copyWith(color: colors.ink),
                ),
                const SizedBox(height: Space.s4),
                Readout(
                  l10n.notesCountReadout(controller.countFor(controller.view)),
                  style: AppText.micro(context),
                ),
              ],
            ),
          ),
          if (open != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: Space.s8),
              child: AppIconButton(
                key: const ValueKey<String>('collection-menu'),
                icon: Icons.more_vert_rounded,
                tooltip: l10n.collectionMenuTooltip,
                onPressed: () => showCollectionActions(
                  context,
                  controller: controller,
                  collection: open,
                ),
              ),
            ),
          AppIconButton(
            key: const ValueKey<String>('new-note'),
            icon: Icons.add_rounded,
            tooltip: l10n.newNote,
            onPressed: widget.onCreate,
            filled: true,
          ),
          const SizedBox(width: Space.s8),
          AppIconButton(
            key: const ValueKey<String>('open-settings'),
            icon: Icons.more_horiz_rounded,
            tooltip: l10n.settings,
            onPressed: widget.onOpenSettings,
          ),
        ],
      ),
    );
  }

  String _title(AppLocalizations l10n, NotesController controller) {
    switch (controller.view.scope) {
      case CollectionScope.all:
        return l10n.appTitle;
      case CollectionScope.unfiled:
        return l10n.noCollection;
      case CollectionScope.collection:
        return controller.openCollection?.name ?? l10n.appTitle;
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
        _SectionLabel(searching ? l10n.sectionPinnedResults : l10n.sectionPinned),
      );
      children.addAll(_tiles(pinned));
    }
    if (rest.isNotEmpty) {
      final label = searching
          ? (pinned.isEmpty ? l10n.sectionResults : l10n.sectionOtherResults)
          : (pinned.isEmpty ? l10n.sectionAllNotes : l10n.sectionNotes);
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
          clipCount: controller.recordingsFor(notes[index].id).length,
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
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.gutter,
        Space.s16,
        Space.gutter,
        Space.s8,
      ),
      child: Row(
        children: <Widget>[
          Text(label.toUpperCase(), style: AppText.micro(context)),
          const SizedBox(width: Space.s12),
          Expanded(child: Container(height: 1, color: colors.line)),
        ],
      ),
    );
  }
}

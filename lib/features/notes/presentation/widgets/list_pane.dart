import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/shared/widgets/layouts/group_label.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_bar.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/empty_states.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/list_header.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/new_note_key.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/note_period.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/note_search_field.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/note_tile.dart';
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
  late final TextEditingController _search = TextEditingController(
    text: widget.controller.query,
  );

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
    final controller = widget.controller;
    final notes = controller.visibleNotes;
    final searching = controller.query.trim().isNotEmpty;

    return Stack(
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ListHeader(
              cubit: controller,
              onCreateCollection: _newCollection,
              onOpenSettings: widget.onOpenSettings,
            ),
            NoteSearchField(
              controller: _search,
              onChanged: controller.setQuery,
            ),
            CollectionBar(controller: controller),
            Expanded(
              child: notes.isEmpty
                  ? _empty(controller, searching)
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 96),
                      children: _sections(context, notes, searching),
                    ),
            ),
          ],
        ),
        // One key starts a note. An empty list already offers its own, so the
        // pill stays away until there is a list for it to float over.
        if (notes.isNotEmpty)
          PositionedDirectional(
            start: Space.gutter,
            bottom: Space.s16,
            child: NewNoteKey(
              label: AppLocalizations.of(context).newNote,
              onPressed: widget.onCreate,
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
        name:
            controller.openCollection?.name ??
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

    // A search answers one question, so it gets one heading rather than a
    // calendar: what matched, newest first.
    if (searching) {
      return <Widget>[
        GroupLabel(
          l10n.sectionResults,
          padding: const EdgeInsetsDirectional.fromSTEB(
            Space.gutter,
            Space.s20,
            Space.gutter,
            Space.s8,
          ),
        ),
        ..._tiles(notes),
      ];
    }

    final pinned = notes.where((note) => note.pinned).toList(growable: false);
    final rest = notes.where((note) => !note.pinned).toList(growable: false);
    final children = <Widget>[];

    if (pinned.isNotEmpty) {
      children
        ..add(
          GroupLabel(
            l10n.sectionPinned,
            padding: const EdgeInsetsDirectional.fromSTEB(
              Space.gutter,
              Space.s20,
              Space.gutter,
              Space.s8,
            ),
          ),
        )
        ..addAll(_tiles(pinned));
    }
    for (final run in groupByPeriod(rest)) {
      children
        ..add(
          GroupLabel(
            _periodLabel(l10n, run.period),
            padding: const EdgeInsetsDirectional.fromSTEB(
              Space.gutter,
              Space.s20,
              Space.gutter,
              Space.s8,
            ),
          ),
        )
        ..addAll(_tiles(run.notes));
    }
    return children;
  }

  String _periodLabel(AppLocalizations l10n, NotePeriod period) {
    switch (period) {
      case NotePeriod.today:
        return l10n.sectionToday;
      case NotePeriod.yesterday:
        return l10n.yesterday;
      case NotePeriod.thisWeek:
        return l10n.sectionThisWeek;
      case NotePeriod.thisMonth:
        return l10n.sectionThisMonth;
      case NotePeriod.earlier:
        return l10n.sectionOlder;
    }
  }

  List<Widget> _tiles(List<Note> notes) {
    final controller = widget.controller;
    final showCollection = controller.view.isAll;
    return <Widget>[
      for (final note in notes)
        NoteTile(
          note: note,
          selected: controller.selectedNote?.id == note.id,
          collectionLabel: showCollection && note.collectionId != null
              ? controller.collectionName(note.collectionId)
              : null,
          clipCount: controller.recordingsFor(note.id).length,
          onTap: () => controller.select(note.id),
        ),
    ];
  }
}

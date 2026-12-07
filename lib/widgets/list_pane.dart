import 'package:material_ui/material_ui.dart';

import '../models/note.dart';
import '../state/notes_controller.dart';
import '../theme/app_theme.dart';
import '../utils/text_utils.dart';
import 'app_icon_button.dart';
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

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final controller = widget.controller;
    final notes = controller.visibleNotes;
    final searching = controller.query.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 10, 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Voice Notes', style: AppText.brand(colors)),
                    const SizedBox(height: 2),
                    Text(
                      countLabel(controller.noteCount),
                      style: AppText.meta(colors),
                    ),
                  ],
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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: NoteSearchField(
            controller: _search,
            onChanged: controller.setQuery,
          ),
        ),
        Expanded(
          child: notes.isEmpty
              ? (searching
                  ? NoSearchResults(
                      query: controller.query.trim(),
                      onClear: () {
                        _search.clear();
                        controller.setQuery('');
                      },
                    )
                  : EmptyNotesList(onCreate: widget.onCreate))
              : ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: _sections(notes, searching),
                ),
        ),
      ],
    );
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
    return <Widget>[
      for (var index = 0; index < notes.length; index++)
        NoteTile(
          note: notes[index],
          selected: widget.controller.selectedNote?.id == notes[index].id,
          onTap: () => widget.controller.select(notes[index].id),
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

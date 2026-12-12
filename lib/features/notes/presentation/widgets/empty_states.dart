import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/empty_body.dart';

/// Shown in the list when there are no notes at all.
class EmptyNotesList extends StatelessWidget {
  const EmptyNotesList({super.key, required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyBody(
      label: l10n.emptyLabel,
      title: l10n.emptyTitle,
      body: l10n.emptyBody,
      actionLabel: l10n.newNote,
      actionKey: const ValueKey<String>('new-note'),
      onAction: onCreate,
    );
  }
}

/// Shown in the list when a search finds nothing.
class NoSearchResults extends StatelessWidget {
  const NoSearchResults({
    super.key,
    required this.query,
    required this.onClear,
  });

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyBody(
      label: l10n.nothingFoundLabel,
      title: l10n.noResultsTitle(query),
      titleDirection: detectDirection(
        query,
        fallback: Directionality.of(context),
      ),
      body: l10n.noResultsBody,
      actionLabel: l10n.clearSearch,
      onAction: onClear,
    );
  }
}

/// Shown in the editor pane on wide screens when no note is open.
class EditorPlaceholder extends StatelessWidget {
  const EditorPlaceholder({super.key, required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyBody(
      label: l10n.emptyLabel,
      title: l10n.editorNothingOpen,
      body: l10n.editorPlaceholderBody,
      actionLabel: l10n.newNote,
      onAction: onCreate,
    );
  }
}

/// Shown when the open collection holds nothing yet.
class EmptyCollection extends StatelessWidget {
  const EmptyCollection({
    super.key,
    required this.name,
    required this.onCreate,
  });

  final String name;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyBody(
      label: l10n.emptyLabel,
      title: name,
      titleDirection: detectDirection(
        name,
        fallback: Directionality.of(context),
      ),
      body: l10n.emptyCollectionBody,
      actionLabel: l10n.newNoteHere,
      actionKey: const ValueKey<String>('new-note'),
      onAction: onCreate,
    );
  }
}

/// Shown when every note has a collection, so the empty bucket is empty.
class EmptyUnfiled extends StatelessWidget {
  const EmptyUnfiled({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyBody(
      label: l10n.emptyLabel,
      title: l10n.emptyUnfiledTitle,
      body: l10n.emptyUnfiledBody,
    );
  }
}

import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';

/// The shape every empty state takes: a small label, a heading, one sentence,
/// and at most one key. No card, no rounded badge, no illustration.
class _EmptyBody extends StatelessWidget {
  const _EmptyBody({
    required this.label,
    required this.title,
    required this.body,
    this.titleDirection,
    this.actionLabel,
    this.onAction,
  });

  final String label;
  final String title;
  final String body;
  final TextDirection? titleDirection;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          Space.gutter + 8,
          Space.s24,
          Space.gutter + 8,
          Space.s40,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(label, style: AppText.micro(context)),
                const SizedBox(width: Space.s8),
                Container(width: 24, height: 1, color: colors.line),
              ],
            ),
            const SizedBox(height: Space.s16),
            Text(
              title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              textDirection: titleDirection,
              style: AppText.h1.copyWith(color: colors.ink),
            ),
            const SizedBox(height: Space.s8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: Text(
                body,
                textAlign: TextAlign.center,
                style: AppText.previewBase.copyWith(color: colors.ink2),
              ),
            ),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(height: Space.s24),
              _Key(label: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: Space.touch),
          padding: const EdgeInsets.symmetric(horizontal: Space.s20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.key - 1),
            border: Border.all(color: colors.line2),
          ),
          child: Text(
            label,
            style: AppText.metaBase.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown in the list when there are no notes at all.
class EmptyNotesList extends StatelessWidget {
  const EmptyNotesList({super.key, required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _EmptyBody(
      label: l10n.emptyLabel,
      title: l10n.emptyTitle,
      body: l10n.emptyBody,
      actionLabel: l10n.newNote,
      onAction: onCreate,
    );
  }
}

/// Shown in the list when a search finds nothing.
class NoSearchResults extends StatelessWidget {
  const NoSearchResults({super.key, required this.query, required this.onClear});

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _EmptyBody(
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
    return _EmptyBody(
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
  const EmptyCollection({super.key, required this.name, required this.onCreate});

  final String name;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _EmptyBody(
      label: l10n.emptyLabel,
      title: name,
      titleDirection: detectDirection(
        name,
        fallback: Directionality.of(context),
      ),
      body: l10n.emptyCollectionBody,
      actionLabel: l10n.newNoteHere,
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
    return _EmptyBody(
      label: l10n.emptyLabel,
      title: l10n.emptyUnfiledTitle,
      body: l10n.emptyUnfiledBody,
    );
  }
}

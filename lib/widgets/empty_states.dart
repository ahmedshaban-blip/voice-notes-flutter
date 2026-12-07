import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class _Mark extends StatelessWidget {
  const _Mark({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: colors.accentWash,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: colors.accent.withValues(alpha: 0.16)),
      ),
      child: Icon(icon, size: 24, color: colors.accent),
    );
  }
}

/// Shown in the list when there are no notes at all.
class EmptyNotesList extends StatelessWidget {
  const EmptyNotesList({super.key, required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const _Mark(icon: Icons.graphic_eq_rounded),
            const SizedBox(height: 18),
            Text('No notes yet', style: AppText.headline(colors)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Text(
                'Start one, then hold the mic and speak. Typing works too.',
                textAlign: TextAlign.center,
                style: AppText.preview(colors).copyWith(fontSize: 14),
              ),
            ),
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New note'),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.ink,
                side: BorderSide(color: colors.line),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: AppText.button(colors),
              ),
            ),
          ],
        ),
      ),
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
    final colors = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.search_off_rounded, size: 26, color: colors.inkFaint),
            const SizedBox(height: 14),
            Text(
              'Nothing matches "$query"',
              textAlign: TextAlign.center,
              style: AppText.headline(colors).copyWith(fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              'Try another word, or clear the search.',
              textAlign: TextAlign.center,
              style: AppText.preview(colors),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: onClear,
              style: TextButton.styleFrom(
                foregroundColor: colors.accent,
                textStyle: AppText.button(colors),
              ),
              child: const Text('Clear search'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown in the editor pane on wide screens when no note is open.
class EditorPlaceholder extends StatelessWidget {
  const EditorPlaceholder({super.key, required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const _Mark(icon: Icons.article_outlined),
            const SizedBox(height: 18),
            Text('Nothing open', style: AppText.headline(colors)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(
                'Pick a note from the list, or start a new one.',
                textAlign: TextAlign.center,
                style: AppText.preview(colors).copyWith(fontSize: 14),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New note'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.accentInk,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: AppText.button(colors),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

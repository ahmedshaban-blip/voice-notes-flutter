import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/shared/widgets/buttons/app_icon_button.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/saved_flash.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/move_sheet.dart';

/// The row above an open note: the way back to the list, the saved flash, and
/// the four things that can be done to the note itself.
class EditorTopBar extends StatelessWidget {
  const EditorTopBar({
    super.key,
    required this.note,
    required this.cubit,
    required this.onCopy,
    required this.onRequestDelete,
    this.onBack,
  });

  final Note note;
  final NotesCubit cubit;
  final VoidCallback onCopy;
  final VoidCallback onRequestDelete;

  /// Null when the editor fills the screen and the list is not beside it.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.s8,
        Space.s8,
        Space.s8,
        Space.s4,
      ),
      child: Row(
        children: <Widget>[
          if (onBack != null) ...<Widget>[
            AppIconButton(
              key: const ValueKey<String>('back-to-list'),
              icon: Icons.arrow_back_rounded,
              tooltip: l10n.tooltipAllNotes,
              side: 38,
              onPressed: onBack!,
            ),
            const SizedBox(width: Space.s12),
          ],
          SavedFlash(controller: cubit),
          const Spacer(),
          AppIconButton(
            key: const ValueKey<String>('move-note'),
            icon: note.collectionId == null
                ? Icons.folder_outlined
                : Icons.folder_rounded,
            tooltip: l10n.tooltipMove,
            side: 38,
            onPressed: () => showMoveSheet(
              context,
              controller: cubit,
              note: note,
            ),
          ),
          AppIconButton(
            key: const ValueKey<String>('pin-note'),
            icon: note.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
            tooltip: note.pinned ? l10n.tooltipUnpin : l10n.tooltipPin,
            side: 38,
            color: note.pinned ? colors.signalInk : null,
            onPressed: () => cubit.togglePin(note.id),
          ),
          AppIconButton(
            key: const ValueKey<String>('copy-note'),
            icon: Icons.copy_rounded,
            tooltip: l10n.tooltipCopy,
            side: 38,
            onPressed: onCopy,
          ),
          // A hairline stands between copying and destroying.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s4),
            child: Container(width: 1, height: 18, color: colors.line),
          ),
          AppIconButton(
            key: const ValueKey<String>('delete-note'),
            icon: Icons.delete_outline_rounded,
            tooltip: l10n.tooltipDeleteNote,
            side: 38,
            color: colors.signalInk,
            onPressed: onRequestDelete,
          ),
        ],
      ),
    );
  }
}

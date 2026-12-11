import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/core/widgets/app_icon_button.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_actions_sheet.dart';

/// The top of the list: what is open, how many notes it holds, and the three
/// keys that add a note, open the collection menu or open the settings.
class ListHeader extends StatelessWidget {
  const ListHeader({
    super.key,
    required this.cubit,
    required this.onCreate,
    required this.onOpenSettings,
  });

  final NotesCubit cubit;
  final VoidCallback onCreate;
  final VoidCallback onOpenSettings;

  /// The name of whatever the list is showing.
  String _title(AppLocalizations l10n) {
    switch (cubit.view.scope) {
      case CollectionScope.all:
        return l10n.appTitle;
      case CollectionScope.unfiled:
        return l10n.noCollection;
      case CollectionScope.collection:
        return cubit.openCollection?.name ?? l10n.appTitle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final open = cubit.openCollection;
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
                  _title(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: direction,
                  style: AppText.h1.copyWith(color: colors.ink),
                ),
                const SizedBox(height: Space.s4),
                Readout(
                  l10n.notesCountReadout(cubit.countFor(cubit.view)),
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
                  controller: cubit,
                  collection: open,
                ),
              ),
            ),
          AppIconButton(
            key: const ValueKey<String>('new-note'),
            icon: Icons.add_rounded,
            tooltip: l10n.newNote,
            onPressed: onCreate,
            filled: true,
          ),
          const SizedBox(width: Space.s8),
          AppIconButton(
            key: const ValueKey<String>('open-settings'),
            icon: Icons.more_horiz_rounded,
            tooltip: l10n.settings,
            onPressed: onOpenSettings,
          ),
        ],
      ),
    );
  }
}

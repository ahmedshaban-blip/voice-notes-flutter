import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/shared/widgets/buttons/app_icon_button.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_actions_sheet.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// The screen's one hero card: the brand gradient with the name of what is
/// open, how many notes it holds, and the keys that add a collection, open its
/// menu or open the settings.
///
/// The keys are solid white with a petrol mark rather than a translucent
/// panel over the gradient: the sheet allows no glass, and a white key is the
/// strongest thing the sheet's palette can put on the gradient.
class ListHeader extends StatelessWidget {
  const ListHeader({
    super.key,
    required this.cubit,
    required this.onCreateCollection,
    required this.onOpenSettings,
  });

  final NotesCubit cubit;
  final VoidCallback onCreateCollection;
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

    Widget key({
      required Key id,
      required IconData icon,
      required String tooltip,
      required VoidCallback onPressed,
    }) =>
        Padding(
          padding: const EdgeInsetsDirectional.only(start: Space.s8),
          child: AppIconButton(
            key: id,
            icon: icon,
            tooltip: tooltip,
            onPressed: onPressed,
            side: 40,
            size: 19,
            color: colors.heroFrom,
            background: colors.onHero,
            radius: 12,
          ),
        );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.gutter,
        Space.s16,
        Space.gutter,
        Space.s4,
      ),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(
          Space.s20,
          Space.s20,
          Space.s16,
          Space.s20,
        ),
        decoration: BoxDecoration(
          gradient: colors.heroGradient,
          borderRadius: BorderRadius.circular(Radii.card),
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
                    style: AppText.display.copyWith(
                      fontSize: AppTypeSize.s29,
                      color: colors.onHero,
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    l10n.notesCount(cubit.countFor(cubit.view)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.previewBase.copyWith(
                      fontSize: AppTypeSize.s13,
                      color: colors.onHero,
                    ),
                  ),
                ],
              ),
            ),
            if (open != null)
              key(
                id: const ValueKey<String>('collection-menu'),
                icon: Icons.more_vert_rounded,
                tooltip: l10n.collectionMenuTooltip,
                onPressed: () => showCollectionActions(
                  context,
                  controller: cubit,
                  collection: open,
                ),
              ),
            key(
              id: const ValueKey<String>('new-collection'),
              icon: Icons.create_new_folder_outlined,
              tooltip: l10n.newCollectionTooltip,
              onPressed: onCreateCollection,
            ),
            key(
              id: const ValueKey<String>('open-settings'),
              icon: Icons.more_horiz_rounded,
              tooltip: l10n.settings,
              onPressed: onOpenSettings,
            ),
          ],
        ),
      ),
    );
  }
}

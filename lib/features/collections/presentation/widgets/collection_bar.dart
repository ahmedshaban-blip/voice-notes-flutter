import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/widgets/app_icon_button.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/channel.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_actions_sheet.dart';

/// The collection selector: a channel strip of labels with mono counts. The
/// open one carries a 2px accent rule sitting on the hairline, and the strip
/// stops at the edge of the screen instead of drawing a box around itself.
class CollectionBar extends StatelessWidget {
  const CollectionBar({
    super.key,
    required this.controller,
    required this.onCreateCollection,
  });

  final NotesCubit controller;
  final VoidCallback onCreateCollection;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final view = controller.view;

    return Container(
      height: 47,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsetsDirectional.only(
                start: Space.gutter,
                end: Space.s8,
              ),
              children: <Widget>[
                Channel(
                  key: const ValueKey<String>('view-all'),
                  label: l10n.allLabel,
                  count: controller.countFor(const CollectionView.all()),
                  selected: view.isAll,
                  onTap: () => controller.openView(const CollectionView.all()),
                ),
                for (final collection in controller.collections)
                  Channel(
                    key: ValueKey<String>('view-${collection.id}'),
                    label: collection.name,
                    count: controller.countFor(
                      CollectionView.collection(collection.id),
                    ),
                    selected: view.collectionId == collection.id,
                    onTap: () => controller.openView(
                      CollectionView.collection(collection.id),
                    ),
                    onLongPress: () => showCollectionActions(
                      context,
                      controller: controller,
                      collection: collection,
                    ),
                  ),
                if (controller.collections.isNotEmpty &&
                    (controller.unfiledCount > 0 ||
                        view.scope == CollectionScope.unfiled))
                  Channel(
                    key: const ValueKey<String>('view-unfiled'),
                    label: l10n.noCollection,
                    count: controller.unfiledCount,
                    selected: view.scope == CollectionScope.unfiled,
                    onTap: () =>
                        controller.openView(const CollectionView.unfiled()),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: Space.s12),
            child: AppIconButton(
              key: const ValueKey<String>('new-collection'),
              icon: Icons.create_new_folder_outlined,
              tooltip: l10n.newCollectionTooltip,
              size: 17,
              onPressed: onCreateCollection,
            ),
          ),
        ],
      ),
    );
  }
}

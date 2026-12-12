import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/collections/domain/entities/collection.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/channel.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/collection_actions_sheet.dart';

/// The collection selector: pills that scroll sideways under the search field.
/// The strip stops at the edge of the screen instead of drawing a box around
/// itself, and the pill for the open collection is filled.
class CollectionBar extends StatelessWidget {
  const CollectionBar({super.key, required this.controller});

  final NotesCubit controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final view = controller.view;

    final chips = <Widget>[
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
          count: controller.countFor(CollectionView.collection(collection.id)),
          selected: view.collectionId == collection.id,
          onTap: () =>
              controller.openView(CollectionView.collection(collection.id)),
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
          onTap: () => controller.openView(const CollectionView.unfiled()),
        ),
    ];

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.only(
          start: Space.gutter,
          end: Space.gutter,
        ),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: Space.s8),
        itemBuilder: (context, index) => chips[index],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';

/// The time on the leading side, then the collection.
class NoteTileMeta extends StatelessWidget {
  const NoteTileMeta({super.key, required this.note, this.collectionLabel});

  final Note note;
  final String? collectionLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final stamp = listStamp(context, note.updated);
    final numeric = RegExp(r'^[0-9:]+$').hasMatch(stamp);
    final style = AppText.metaBase.copyWith(color: colors.ink3);
    return Row(
      children: <Widget>[
        if (numeric)
          Readout(stamp, style: style)
        else
          Text(stamp, style: style, maxLines: 1),
        if (collectionLabel != null) ...<Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s8),
            child: Text('·', style: style),
          ),
          Flexible(
            child: Text(
              collectionLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: detectDirection(
                collectionLabel!,
                fallback: Directionality.of(context),
              ),
              style: style,
            ),
          ),
        ],
      ],
    );
  }
}

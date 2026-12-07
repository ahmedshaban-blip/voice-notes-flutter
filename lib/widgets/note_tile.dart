import 'package:material_ui/material_ui.dart';

import '../models/note.dart';
import '../theme/app_theme.dart';
import '../utils/text_utils.dart';

class NoteTile extends StatelessWidget {
  const NoteTile({
    super.key,
    required this.note,
    required this.selected,
    required this.onTap,
    this.showDivider = true,
    this.collectionLabel,
  });

  final Note note;
  final bool selected;
  final VoidCallback onTap;
  final bool showDivider;

  /// Shown after the timestamp when the list mixes several collections.
  final String? collectionLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final direction = detectDirection('${note.title} ${note.body}');

    return Material(
      color: selected ? colors.accentWash : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: showDivider ? colors.line : Colors.transparent,
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                width: 3,
                height: 36,
                margin: const EdgeInsets.only(top: 2, right: 11),
                decoration: BoxDecoration(
                  color: selected ? colors.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Directionality(
                      textDirection: direction,
                      child: Row(
                        children: <Widget>[
                          if (note.pinned) ...<Widget>[
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.only(right: 7, top: 1),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.signal,
                            ),
                          ),
                        ],
                          Expanded(
                            child: Text(
                              note.displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: direction,
                              style: AppText.noteTitle(colors),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      note.previewText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: direction,
                      style: AppText.preview(colors),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Text(
                          formatStamp(note.updated),
                          style: AppText.meta(colors),
                        ),
                        if (collectionLabel != null) ...<Widget>[
                          Text('  ·  ', style: AppText.meta(colors)),
                          Flexible(
                            child: Text(
                              collectionLabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: detectDirection(collectionLabel!),
                              style: AppText.meta(colors)
                                  .copyWith(color: colors.inkMuted),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

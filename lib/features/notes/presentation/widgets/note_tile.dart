import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';

/// One note in the list: title, two lines of preview, then the time and the
/// collection. The selected row carries a 2px accent bar on its leading edge,
/// which is the only mark the list uses.
class NoteTile extends StatelessWidget {
  const NoteTile({
    super.key,
    required this.note,
    required this.selected,
    required this.onTap,
    this.showDivider = true,
    this.collectionLabel,
    this.clipCount = 0,
  });

  final Note note;
  final bool selected;
  final VoidCallback onTap;
  final bool showDivider;

  /// Shown after the timestamp when the list mixes several collections.
  final String? collectionLabel;

  /// How many recordings this note keeps. Zero draws nothing.
  final int clipCount;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final direction = detectDirection(
      '${note.title} ${note.body}',
      fallback: Directionality.of(context),
    );

    return Material(
      color: selected ? colors.panelHi : Colors.transparent,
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
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // The current position: a 2px bar, no other mark.
                Container(
                  width: 2,
                  color: selected ? colors.signal : Colors.transparent,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      14,
                      13,
                      Space.s16,
                      13,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                                style: AppText.rowTitle.copyWith(
                                  color: colors.ink,
                                ),
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                _preview(l10n),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textDirection: direction,
                                style: AppText.previewBase.copyWith(
                                  color: colors.ink2,
                                ),
                              ),
                              const SizedBox(height: Space.s8),
                              _meta(context, colors, l10n),
                            ],
                          ),
                        ),
                        if (clipCount > 0) ...<Widget>[
                          const SizedBox(width: Space.s12),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Readout(
                                  '$clipCount×',
                                  style: AppText.readout(context).copyWith(
                                    color: colors.ink3,
                                  ),
                                ),
                                const SizedBox(width: Space.s4),
                                Icon(
                                  Icons.graphic_eq_rounded,
                                  size: 12,
                                  color: colors.ink3,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The time on the leading side, then the collection.
  Widget _meta(BuildContext context, AppColors colors, AppLocalizations l10n) {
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

  String _title(AppLocalizations l10n) {
    final trimmed = note.title.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final line = note.body.trim().split('\n').first.trim();
    if (line.isEmpty) return l10n.untitled;
    return line.length > 60 ? '${line.substring(0, 60).trimRight()}…' : line;
  }

  String _preview(AppLocalizations l10n) {
    final body = note.body.trim();
    if (body.isEmpty) return l10n.emptyNote;
    return body.replaceAll(RegExp(r'\s+'), ' ');
  }
}

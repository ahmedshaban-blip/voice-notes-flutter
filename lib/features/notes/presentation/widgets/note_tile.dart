import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/note_tile_meta.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// One note in the list, as a card: its title, two lines of what it says, and
/// the date at the far end. The open note is marked by the accent on its
/// border, which is the only mark the list uses.
class NoteTile extends StatelessWidget {
  const NoteTile({
    super.key,
    required this.note,
    required this.selected,
    required this.onTap,
    this.collectionLabel,
    this.clipCount = 0,
  });

  final Note note;
  final bool selected;
  final VoidCallback onTap;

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
    final radius = BorderRadius.circular(Radii.card);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.gutter,
        0,
        Space.gutter,
        Space.s12,
      ),
      child: Material(
        color: selected ? colors.panelHi : colors.panel,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? colors.brand : colors.line,
                width: selected ? 1.6 : 1,
              ),
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(
              Space.s16,
              14,
              Space.s16,
              14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _title(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: direction,
                  style: AppText.rowTitle.copyWith(
                    fontSize: AppTypeSize.s16,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: Space.s4),
                Text(
                  _preview(l10n),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textDirection: direction,
                  style: AppText.previewBase.copyWith(color: colors.ink2),
                ),
                const SizedBox(height: Space.s12),
                Row(
                  children: <Widget>[
                    if (clipCount > 0) ...<Widget>[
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
                    const Spacer(),
                    Flexible(
                      child: NoteTileMeta(
                        note: note,
                        collectionLabel: collectionLabel,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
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

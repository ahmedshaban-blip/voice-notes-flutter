import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor/bar_key.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// The delete confirmation: a bar under the top bar, not a dialog. It names
/// what will go, and only the filled key does it.
class DeleteNoteBar extends StatelessWidget {
  const DeleteNoteBar({
    super.key,
    required this.title,
    required this.clipCount,
    required this.onCancel,
    required this.onConfirm,
  });

  /// The note as the list calls it.
  final String title;

  /// How many voice clips go with it.
  final int clipCount;

  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(
        Space.s12,
        Space.s4,
        Space.s12,
        Space.s8,
      ),
      decoration: BoxDecoration(
        color: colors.panelHi,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: colors.signal),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  Space.s12,
                  Space.s12,
                  Space.s8,
                  Space.s12,
                ),
                child: Text(
                  l10n.deleteNoteConfirm(title, clipCount),
                  style: AppText.previewBase.copyWith(
                    fontSize: AppTypeSize.s13,
                    color: colors.ink,
                  ),
                ),
              ),
            ),
            Center(
              child: BarKey(label: l10n.cancel, onPressed: onCancel),
            ),
            const SizedBox(width: Space.s8),
            Center(
              child: BarKey(
                label: l10n.delete,
                onPressed: () => unawaited(Future<void>.sync(onConfirm)),
                background: colors.signal,
                foreground: colors.onSignal,
              ),
            ),
            const SizedBox(width: Space.s12),
          ],
        ),
      ),
    );
  }
}

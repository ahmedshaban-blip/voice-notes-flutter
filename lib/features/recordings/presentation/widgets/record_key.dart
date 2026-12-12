import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

class RecordKey extends StatelessWidget {
  const RecordKey({
    super.key,
    required this.recording,
    required this.elapsed,
    required this.enabled,
    required this.onTap,
  });

  final bool recording;
  final Duration elapsed;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final foreground = recording ? colors.onSignal : colors.ink2;

    return Semantics(
      button: true,
      enabled: enabled,
      label: recording ? l10n.panelStop : l10n.panelRecord,
      child: Material(
        color: recording ? colors.signal : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.key - 1),
        child: InkWell(
          key: const ValueKey<String>('clip-record'),
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            decoration: recording
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(Radii.key - 1),
                    border: Border.all(color: colors.line2),
                  ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (recording)
                  Container(
                    width: 9,
                    height: 9,
                    color: colors.onSignal,
                  )
                else
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.line2,
                    ),
                  ),
                const SizedBox(width: Space.s8),
                Text(
                  recording ? l10n.panelStop : l10n.panelRecord,
                  style: AppText.metaBase.copyWith(
                    fontSize: AppTypeSize.s12_5,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
                if (recording) ...<Widget>[
                  const SizedBox(width: Space.s8),
                  Readout(
                    clock(elapsed),
                    style: AppText.readout(context).copyWith(
                      color: colors.onSignal,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One clip: a play key, the rule, the length, then what it is and what can be
/// done with it.

import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// One collection as a pill: its name and how many notes it holds. The open
/// one is filled with ink and takes the page colour for its words, which is
/// the strongest contrast in the palette without spending the accent.
class Channel extends StatelessWidget {
  const Channel({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final direction = detectDirection(
      label,
      fallback: Directionality.of(context),
    );
    final foreground = selected ? colors.onControl : colors.ink;
    final radius = BorderRadius.circular(Radii.pill);

    return Material(
      color: selected ? colors.controlFill : colors.panelHi,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: radius,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: Space.s16),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: direction,
                  style: AppText.previewBase.copyWith(
                    fontSize: AppTypeSize.s13_5,
                    height: 1.3,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: foreground,
                  ),
                ),
              ),
              const SizedBox(width: Space.s8),
              Readout(
                '$count',
                style: AppText.readout(context).copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

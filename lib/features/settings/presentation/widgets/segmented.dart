import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// One choice out of a few, as a mist pill with the chosen plate filled with
/// ink: the strongest contrast in the palette without spending the coral, which
/// belongs to the primary action alone.
class Segmented extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onPick,
  });

  /// The value and the words for each plate, in reading order.
  final List<(String, String)> options;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: colors.panelHi,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: <Widget>[
          for (final option in options)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onPick(option.$1),
                child: AnimatedContainer(
                  duration: Motion.state,
                  curve: Motion.curve,
                  constraints: const BoxConstraints(minHeight: 38),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected == option.$1
                        ? colors.controlFill
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(Radii.card - 4),
                  ),
                  child: Text(
                    option.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.metaBase.copyWith(
                      fontSize: AppTypeSize.s13,
                      fontWeight: FontWeight.w600,
                      color: selected == option.$1
                          ? colors.onControl
                          : colors.ink2,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

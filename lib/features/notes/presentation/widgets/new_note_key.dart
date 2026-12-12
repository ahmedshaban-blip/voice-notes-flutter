import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// The one filled key on the list: a pill at the foot of the screen that
/// starts a note. It carries the accent, which is the whole of the accent on
/// an idle list.
class NewNoteKey extends StatelessWidget {
  const NewNoteKey({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(Radii.pill);

    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        waitDuration: const Duration(milliseconds: 600),
        child: Material(
          key: const ValueKey<String>('new-note'),
          color: colors.signal,
          borderRadius: radius,
          child: InkWell(
            onTap: onPressed,
            borderRadius: radius,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: Space.s20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.add_rounded, size: 20, color: colors.onSignal),
                  const SizedBox(width: Space.s8),
                  Text(
                    label,
                    maxLines: 1,
                    style: AppText.metaBase.copyWith(
                      fontSize: AppTypeSize.s14_5,
                      fontWeight: FontWeight.w600,
                      color: colors.onSignal,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

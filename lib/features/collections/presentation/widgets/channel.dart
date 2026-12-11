import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';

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

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: Space.s20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: direction,
                      style: AppText.previewBase.copyWith(
                        fontSize: 14.5,
                        height: 1.4,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? colors.ink : colors.ink2,
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s8),
                  Readout(
                    '$count',
                    style: AppText.micro(context).copyWith(
                      color: selected ? colors.ink2 : colors.ink3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s8),
            Container(
              height: 2,
              color: selected ? colors.signal : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a collection name. Returns null when cancelled.

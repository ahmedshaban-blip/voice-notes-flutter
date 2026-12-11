import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// The words the recogniser currently believes, under the body, so the user
/// can watch a sentence arrive before it is final.
class InterimLine extends StatelessWidget {
  const InterimLine({super.key, required this.text, required this.direction});

  final String text;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnimatedSize(
      duration: const Duration(milliseconds: 160),
      alignment: Alignment.topCenter,
      child: text.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 7, right: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.signal,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textDirection: direction,
                      style: AppText.preview(colors).copyWith(
                        fontStyle: FontStyle.italic,
                        color: colors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

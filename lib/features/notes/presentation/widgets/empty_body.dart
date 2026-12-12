import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/empty_key.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// The shape every empty state takes: a small label, a heading, one sentence,
/// and at most one key. No card, no rounded badge, no illustration.
class EmptyBody extends StatelessWidget {
  const EmptyBody({
    super.key,
    required this.label,
    required this.title,
    required this.body,
    this.titleDirection,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final String label;
  final String title;
  final String body;
  final TextDirection? titleDirection;
  final String? actionLabel;

  /// The key the one action carries. The list gives it the same key as the
  /// new-note pill, because only one of the two is ever on screen.
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          Space.gutter + 8,
          Space.s24,
          Space.gutter + 8,
          Space.s40,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppText.metaBase.copyWith(
                fontSize: AppTypeSize.s13,
                fontWeight: FontWeight.w600,
                color: colors.ink3,
              ),
            ),
            const SizedBox(height: Space.s16),
            Text(
              title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              textDirection: titleDirection,
              style: AppText.h1.copyWith(color: colors.ink),
            ),
            const SizedBox(height: Space.s8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: Text(
                body,
                textAlign: TextAlign.center,
                style: AppText.previewBase.copyWith(color: colors.ink2),
              ),
            ),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(height: Space.s24),
              EmptyKey(
                key: actionKey,
                label: actionLabel!,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

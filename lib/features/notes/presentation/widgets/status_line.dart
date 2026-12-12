import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// The line that replaces the snackbar.
///
/// It sits in the layout instead of floating over it, it names what failed and
/// what is still safe, and it stays until the user does something: an error
/// that disappears on its own is an error nobody read.
class StatusLine extends StatelessWidget {
  const StatusLine({
    super.key,
    required this.message,
    this.isError = false,
    this.onRetry,
  });

  final String message;
  final bool isError;

  /// Shown as "Try again" when the failed action can simply be run again.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final text = AppText.previewBase.copyWith(
      fontSize: 12.5,
      height: 1.35,
      color: isError ? colors.ink : colors.ink2,
    );

    return Container(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(
          top: BorderSide(color: colors.line),
          bottom: BorderSide(color: colors.line),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (isError) Container(width: 2, color: colors.signal),
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  isError ? 12 : Space.gutter,
                  Space.s8,
                  Space.s8,
                  Space.s8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (isError) ...<Widget>[
                      Text(
                        l10n.errorLabel,
                        style: AppText.micro(context).copyWith(
                          color: colors.signalInk,
                        ),
                      ),
                      const SizedBox(height: Space.s4),
                    ],
                    Text(message, style: text),
                  ],
                ),
              ),
            ),
            if (onRetry != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: Space.s12),
                child: Center(
                  child: _RetryKey(onPressed: onRetry!, label: l10n.retry),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RetryKey extends StatelessWidget {
  const _RetryKey({required this.onPressed, required this.label});

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: Space.s12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.key - 1),
            border: Border.all(color: colors.line2),
          ),
          child: Text(
            label,
            style: AppText.metaBase.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

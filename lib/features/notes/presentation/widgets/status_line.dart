import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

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
      fontSize: AppTypeSize.s12_5,
      height: 1.35,
      color: isError ? colors.ink : colors.ink2,
    );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.s12,
        Space.s8,
        Space.s12,
        Space.s8,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: colors.panelHi,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: isError ? colors.signal : colors.line),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    Space.s14,
                    Space.s12,
                    Space.s8,
                    Space.s12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (isError) ...<Widget>[
                        Text(
                          l10n.errorLabel,
                          style: AppText.micro(context)
                              .copyWith(color: colors.signalInk),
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
              fontSize: AppTypeSize.s12_5,
              fontWeight: FontWeight.w600,
              color: colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

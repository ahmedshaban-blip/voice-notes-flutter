import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/collections/presentation/widgets/filled_key.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

Future<String?> showCollectionNameDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initial = '',
}) {
  final colors = AppColors.of(context);
  final l10n = AppLocalizations.of(context);
  var typed = initial;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      void submit() {
        final name = typed.trim();
        if (name.isEmpty) return;
        Navigator.of(dialogContext).pop(name);
      }

      return AlertDialog(
        backgroundColor: colors.panel,
        title: Text(
          title,
          style: AppText.display.copyWith(
            fontSize: AppTypeSize.s20,
            color: colors.ink,
          ),
        ),
        content: TextFormField(
          key: const ValueKey<String>('collection-name-field'),
          initialValue: initial,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onChanged: (value) => typed = value,
          onFieldSubmitted: (_) => submit(),
          textDirection: detectDirection(
            initial,
            fallback: Directionality.of(context),
          ),
          cursorColor: colors.signal,
          style: AppText.previewBase.copyWith(
            fontSize: AppTypeSize.s15,
            height: 1.4,
            color: colors.ink,
          ),
          decoration: InputDecoration(
            hintText: l10n.nameHint,
            hintStyle: AppText.previewBase.copyWith(
              fontSize: AppTypeSize.s15,
              height: 1.4,
              color: colors.ink3,
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              l10n.cancel,
              style: AppText.metaBase.copyWith(
                fontSize: AppTypeSize.s13_5,
                fontWeight: FontWeight.w600,
                color: colors.ink2,
              ),
            ),
          ),
          FilledKey(
            label: confirmLabel,
            onPressed: submit,
            background: colors.signal,
            foreground: colors.onSignal,
          ),
        ],
      );
    },
  );
}

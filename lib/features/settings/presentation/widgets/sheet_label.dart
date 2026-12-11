import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

class SheetLabel extends StatelessWidget {
  const SheetLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: Row(
        children: <Widget>[
          Text(text.toUpperCase(), style: AppText.micro(context)),
          const SizedBox(width: Space.s12),
          Expanded(child: Container(height: 1, color: colors.line)),
        ],
      ),
    );
  }
}

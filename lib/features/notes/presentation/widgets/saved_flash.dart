import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';

/// Small "Saved" confirmation that fades in after each write.
class SavedFlash extends StatefulWidget {
  const SavedFlash({super.key, required this.controller});

  final NotesCubit controller;

  @override
  State<SavedFlash> createState() => _SavedFlashState();
}

class _SavedFlashState extends State<SavedFlash> {
  Timer? _timer;
  StreamSubscription<NotesState>? _sub;
  bool _visible = false;
  DateTime? _lastSeen;

  @override
  void initState() {
    super.initState();
    _lastSeen = widget.controller.lastSavedAt;
    _sub = widget.controller.stream.listen((_) => _onControllerChanged());
  }

  void _onControllerChanged() {
    final savedAt = widget.controller.lastSavedAt;
    if (savedAt != null && savedAt != _lastSeen) {
      _lastSeen = savedAt;
      _show();
    }
  }

  void _show() {
    if (!mounted) return;
    setState(() => _visible = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 260),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.check_rounded, size: 13, color: colors.inkFaint),
          const SizedBox(width: 5),
          Text(AppLocalizations.of(context).saved, style: AppText.meta(colors)),
        ],
      ),
    );
  }
}

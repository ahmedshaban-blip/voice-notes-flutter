import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_version.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';

/// Holds the designed splash over the app for a moment, then fades it out.
///
/// The list is built underneath from the first frame, so the fade reveals a
/// screen that is already laid out. Nothing here reports progress: the app is
/// either ready or it is not, and a bar that lies about it is worse than none.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});

  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _fading = false;
  bool _gone = false;
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    _hold = Timer(Motion.splash, () {
      if (mounted) setState(() => _fading = true);
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        if (!_gone)
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _fading ? 0 : 1,
              duration: Motion.splashOut,
              curve: Motion.curve,
              onEnd: () {
                if (mounted && _fading) setState(() => _gone = true);
              },
              child: const SplashScreen(),
            ),
          ),
      ],
    );
  }
}

/// The splash: one hairline down the margin, the wordmark at the bottom, a
/// status LED over it, and the version readout in the far corner.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final locale = Localizations.localeOf(context);
    final l10n = AppLocalizations.of(context);
    final other = locale.languageCode == 'ar' ? const Locale('en') : const Locale('ar');
    final otherTitle = lookupAppLocalizations(other).appTitle;

    return ColoredBox(
      color: colors.bg,
      child: Stack(
        children: <Widget>[
          // The rule that ties the wordmark to the margin.
          PositionedDirectional(
            start: Space.gutter,
            top: 0,
            bottom: 0,
            child: Container(width: 1, color: colors.line),
          ),
          PositionedDirectional(
            start: Space.gutter,
            top: 44,
            child: Container(width: 14, height: 1, color: colors.line2),
          ),
          PositionedDirectional(
            end: Space.gutter,
            top: 14,
            child: _Readout(
              text: l10n.splashVersion(appVersion).toUpperCase(),
            ),
          ),
          PositionedDirectional(
            start: Space.gutter + 14,
            end: Space.gutter,
            bottom: 44,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.signal,
                      ),
                    ),
                    const SizedBox(width: Space.s8),
                    Text(
                      l10n.splashReady,
                      style: AppText.micro(context),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s12),
                Text(
                  l10n.appTitle,
                  style: AppText.display.copyWith(color: colors.ink),
                ),
                const SizedBox(height: Space.s4),
                Text(
                  otherTitle,
                  style: AppText.previewBase.copyWith(
                    fontSize: 13,
                    color: colors.ink2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A machine number: always left-to-right, never mirrored.
class _Readout extends StatelessWidget {
  const _Readout({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(text, style: AppText.micro(context)),
    );
  }
}

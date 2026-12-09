import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'package:gyra/shell/strings.dart';
import 'package:gyra/shell/gyra_colors.dart';
import 'package:gyra/shell/gyra_primary_button.dart';
import 'package:gyra/shell/gyra_widgets.dart';

/// Resume and quit. The belt is frozen; these controls are not.
class PausePanel extends StatelessWidget {
  const PausePanel({required this.onResume, required this.onMenu, super.key});

  final VoidCallback onResume;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(opacity: t, child: child);
      },
      child: _panel(s),
    );
  }

  Widget _panel(Strings s) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: Material(
        color: const Color(0xCC0B1028),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Icon(
                      Icons.pause_circle_filled_rounded,
                      color: GyraColors.sun,
                      size: 72,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.paused,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: GyraColors.cream,
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.beltFrozen,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: GyraColors.mist,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 36),
                    Reveal(
                      pop: true,
                      offset: 0,
                      child: GyraPrimaryButton(
                        label: s.resume,
                        icon: Icons.play_arrow_rounded,
                        onPressed: onResume,
                      ),
                    ),
                    const SizedBox(height: 14),
                    GyraSecondaryButton(
                      label: s.menu,
                      icon: Icons.home_rounded,
                      onPressed: onMenu,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.quitWarning,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: GyraColors.mist,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

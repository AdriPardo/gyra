import 'package:material_ui/material_ui.dart';

import 'package:gyra/shell/strings.dart';
import 'package:gyra/shell/gyra_colors.dart';
import 'package:gyra/shell/gyra_scope.dart';
import 'package:gyra/shell/gyra_widgets.dart';

/// A titled screen with a round back control, the coin count, and the night
/// background.
class GyraPage extends StatelessWidget {
  const GyraPage({
    required this.title,
    required this.child,
    this.showCoins = true,
    super.key,
  });

  final String title;
  final Widget child;
  final bool showCoins;

  @override
  Widget build(BuildContext context) {
    final services = GyraScope.watch(context);
    return Scaffold(
      backgroundColor: GyraColors.inkDeep,
      body: NightBackground(
        shapes: 5,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 16, 4),
                child: Row(
                  children: <Widget>[
                    RoundIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: Strings.of(context).back,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: GyraColors.cream,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (showCoins && services != null)
                      CoinPill(coins: services.progress.save.coins),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

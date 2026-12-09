import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gyra/game/gyra_playfield.dart';
import 'package:gyra/rules/difficulty.dart';
import 'package:gyra/rules/round.dart';
import 'package:gyra/rules/round_config.dart';

void main() {
  testWidgets('a tap on the right turns clockwise, on the left back', (
    WidgetTester tester,
  ) async {
    final GyraPlayfield game = GyraPlayfield(
      round: Round(
        config: const RoundConfig(
          spawnInterval: 1000,
          difficultySteps: <DifficultyStep>[],
        ),
      ),
    );
    var clicks = 0;
    game.onTurn = () => clicks += 1;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 400,
            height: 700,
            child: GameWidget<GyraPlayfield>(game: game),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final Offset origin = tester.getTopLeft(
      find.byType(GameWidget<GyraPlayfield>),
    );
    await tester.tapAt(origin + const Offset(340, 400));
    await tester.pump();
    expect(game.round.rotation, 1);
    await tester.tapAt(origin + const Offset(40, 400));
    await tester.pump();
    await tester.tapAt(origin + const Offset(40, 200));
    await tester.pump();
    expect(game.round.rotation, -1);
    expect(clicks, 3);
    game.pauseRound();
    await tester.tapAt(origin + const Offset(340, 400));
    await tester.pump();
    expect(game.round.rotation, -1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    game.hud.dispose();
  });
}

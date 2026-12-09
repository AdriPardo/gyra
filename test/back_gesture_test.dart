import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gyra/core/route_names.dart';
import 'package:gyra/game/gyra_playfield.dart';
import 'package:gyra/progression/player_progress.dart';
import 'package:gyra/progression/player_save.dart';
import 'package:gyra/services/gyra_services.dart';
import 'package:gyra/shell/gyra_app.dart';

Future<GyraPlayfield> startRound(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final GyraServices services = GyraServices(
    progress: PlayerProgress(
      initial: const PlayerSave.initial().copyWith(hintSeen: true),
    ),
    trackSession: false,
  );
  await tester.pumpWidget(
    GyraApp(services: services, locale: const Locale('en')),
  );
  await tester.pump();
  await tester.pump();
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .pushNamed(RouteNames.gameplay);
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return tester
      .widget<GameWidget<GyraPlayfield>>(
        find.byType(GameWidget<GyraPlayfield>),
      )
      .game!;
}

void main() {
  testWidgets('Android back pauses the round instead of leaving it', (
    tester,
  ) async {
    final GyraPlayfield game = await startRound(tester);
    expect(game.round.isPaused, isFalse);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(GameWidget<GyraPlayfield>), findsOneWidget);
    expect(game.round.isPaused, isTrue);
    expect(game.round.isGameOver, isFalse);
  });

  testWidgets('an iOS edge swipe does not drop the round', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final GyraPlayfield game = await startRound(tester);
      await tester.dragFrom(const Offset(4, 500), const Offset(300, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(GameWidget<GyraPlayfield>), findsOneWidget);
      expect(game.round.isGameOver, isFalse);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

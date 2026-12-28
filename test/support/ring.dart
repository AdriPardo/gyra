import 'package:gyra/game/gyra_playfield.dart';
import 'package:gyra/rules/ball.dart';
import 'package:gyra/rules/landing.dart';
import 'package:gyra/rules/object_color.dart';
import 'package:gyra/rules/round.dart';

/// Turns the ring so [segment] faces the next ball's spoke, then drops that
/// ball onto it. The test stand-in for a player who turned and waited.
///
/// [at] is how far down its spoke the ball was when the ring was turned:
/// turning in at 0.7 or later counts as a clutch catch.
Landing land(Round round, ObjectColor segment, {double at = 0}) {
  final Ball? lead = round.lead;
  if (lead == null) {
    throw StateError('No ball is falling.');
  }
  lead.position = at;
  final int slot = round.laneSlot(lead.lane);
  var guard = 0;
  while (round.segmentAt(slot) != segment && guard < 12) {
    if (!round.turn(clockwise: true)) {
      break;
    }
    guard += 1;
  }
  if (!round.catches(lead)) {
    // Step past the grace after the last lost life, so each wrong landing a
    // test asks for costs a life, like separate slips would.
    round.endGrace();
  }
  lead.position = 1;
  round.tick(1e-6);
  final List<Landing> landings = round.takeLandings();
  if (landings.isEmpty) {
    throw StateError('The ball did not land.');
  }
  return landings.first;
}

/// [land] for a playfield, then pushes the numbers to the HUD.
Landing landOn(GyraPlayfield game, ObjectColor segment) {
  final Landing landing = land(game.round, segment);
  game.syncHud();
  return landing;
}

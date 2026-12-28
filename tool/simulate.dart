// ignore_for_file: avoid_print
// Balance simulation: bots of different skill play endless rounds.
// Run: dart run tool/simulate.dart
import 'dart:math';

import 'package:gyra/rules/ball.dart';
import 'package:gyra/rules/round.dart';

class Bot {
  Bot(
    this.name, {
    required this.tapGap,
    required this.slip,
    required this.lookAhead,
  });
  final String name;
  final double tapGap; // seconds between taps
  final double slip; // chance a tap goes the wrong way
  final double lookAhead; // only reacts to balls landing within this time
}

void main() {
  final List<Bot> bots = <Bot>[
    Bot('novato', tapGap: 0.32, slip: 0.08, lookAhead: 1.6),
    Bot('medio', tapGap: 0.2, slip: 0.04, lookAhead: 1.4),
    Bot('bueno', tapGap: 0.14, slip: 0.02, lookAhead: 1.2),
    Bot('pro', tapGap: 0.1, slip: 0.01, lookAhead: 1.0),
    Bot('perfecto', tapGap: 0.05, slip: 0, lookAhead: 0.8),
  ];
  for (final Bot bot in bots) {
    final List<int> scores = <int>[];
    final List<double> times = <double>[];
    for (var seed = 0; seed < 40; seed++) {
      final Random r = Random(seed * 7 + 1);
      final Round round = Round(random: Random(seed));
      round.begin();
      double cooldown = 0;
      const double dt = 1 / 60;
      while (!round.isGameOver && round.elapsed < 900) {
        round.tick(dt);
        cooldown -= dt;
        final Ball? lead = round.lead;
        if (lead == null || cooldown > 0) continue;
        if (round.timeToLand(lead) > bot.lookAhead) continue;
        final int steps = round.stepsToCatch(lead);
        if (steps == 0) continue;
        bool cw = steps > 0;
        if (r.nextDouble() < bot.slip) cw = !cw;
        final int before = round.lives;
        round.turn(clockwise: cw);
        if (before != round.lives) {}
        cooldown = bot.tapGap;
      }
      scores.add(round.score);
      times.add(round.elapsed);
    }
    scores.sort();
    times.sort();
    print(
      '${bot.name.padRight(8)} score p50 ${scores[20]} p90 ${scores[36]} '
      'max ${scores.last}  time p50 ${times[20].toStringAsFixed(0)}s '
      'p90 ${times[36].toStringAsFixed(0)}s',
    );
  }
}

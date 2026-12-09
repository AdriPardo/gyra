import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:gyra/game/ring_layout.dart';
import 'package:gyra/rules/adaptive_pace.dart';
import 'package:gyra/rules/ball.dart';
import 'package:gyra/rules/difficulty.dart';
import 'package:gyra/rules/landing.dart';
import 'package:gyra/rules/object_color.dart';
import 'package:gyra/rules/round.dart';
import 'package:gyra/rules/round_config.dart';
import 'package:gyra/rules/round_event.dart';

import 'support/ring.dart';

const RoundConfig calm = RoundConfig(
  spawnInterval: 1000,
  difficultySteps: <DifficultyStep>[],
);

void main() {
  group('the ring', () {
    test('starts with red on top and turns one segment per tap', () {
      final Round round = Round(config: calm);
      expect(round.ringOrder, <ObjectColor>[
        ObjectColor.red,
        ObjectColor.blue,
        ObjectColor.yellow,
      ]);
      expect(round.segmentAt(0), ObjectColor.red);
      // Clockwise: the segment just counterclockwise of the top comes up.
      expect(round.turn(clockwise: true), isTrue);
      expect(round.segmentAt(0), ObjectColor.yellow);
      expect(round.slotOf(ObjectColor.red), 1);
      round.turn(clockwise: false);
      round.turn(clockwise: false);
      expect(round.segmentAt(0), ObjectColor.blue);
      expect(round.turns, 3);
    });

    test('does not turn while paused or after game over', () {
      final Round round = Round(config: calm)..begin();
      round.pause();
      expect(round.turn(clockwise: true), isFalse);
      round.resume();
      expect(round.turn(clockwise: true), isTrue);
    });

    test('stepsToCatch takes the short way round', () {
      final Round round = Round(
        config: const RoundConfig(
          spawnInterval: 1000,
          openingColors: 5,
          difficultySteps: <DifficultyStep>[],
        ),
      );
      final Ball ball = round.spawn(color: ObjectColor.purple)!;
      // Purple is the last segment, one step counterclockwise of the top.
      expect(round.stepsToCatch(ball), 1);
      round.turn(clockwise: true);
      expect(round.stepsToCatch(ball), 0);
      expect(round.catches(ball), isTrue);
    });
  });

  group('landings', () {
    test('the right color scores and keeps the combo going', () {
      final Round round = Round(config: calm);
      round.spawn(color: ObjectColor.blue);
      final Landing first = land(round, ObjectColor.blue);
      expect(first.correct, isTrue);
      expect(round.score, 10);
      expect(round.combo, 1);
      expect(round.sortedOf(ObjectColor.blue), 1);
    });

    test('the wrong color costs a life and the combo', () {
      final Round round = Round(config: calm);
      round.spawn(color: ObjectColor.blue);
      land(round, ObjectColor.blue);
      round.spawn(color: ObjectColor.red);
      final Landing miss = land(round, ObjectColor.yellow);
      expect(miss.correct, isFalse);
      expect(miss.costLife, isTrue);
      expect(round.lives, 2);
      expect(round.combo, 0);
      expect(round.lastEvent, RoundEvent.wrong);
      expect(round.toResult().livesLostToMisses, 1);
    });

    test('a second slip right after a lost life costs no extra life', () {
      final Round round = Round(
        config: const RoundConfig(
          spawnInterval: 1000,
          openingLanes: 2,
          openingColors: 4,
          difficultySteps: <DifficultyStep>[],
        ),
      )..begin();
      round.objects.clear();
      // Two balls that the ring as it stands gets wrong, landing together.
      final Ball a = round.spawn(color: ObjectColor.blue, lane: 0)!;
      final Ball b = round.spawn(color: ObjectColor.red, lane: 1)!;
      expect(round.catches(a), isFalse);
      expect(round.catches(b), isFalse);
      a.position = 1;
      b.position = 1;
      round.tick(0.001);
      expect(round.lives, 2);
      expect(round.mistakes, 1);
    });

    test('a clutch catch needs the turn in the last stretch', () {
      final Round round = Round(config: calm);
      round.spawn(color: ObjectColor.blue);
      expect(land(round, ObjectColor.blue, at: 0.2).perfect, isFalse);
      round.spawn(color: ObjectColor.yellow);
      final Landing late = land(round, ObjectColor.yellow, at: 0.8);
      expect(late.perfect, isTrue);
      expect(late.pointsAwarded, 15);
      expect(round.perfectSorts, 1);
    });

    test('a ball already lined up when it appears is never clutch', () {
      final Round round = Round(config: calm);
      round.spawn(color: ObjectColor.red);
      expect(land(round, ObjectColor.red, at: 0.9).perfect, isFalse);
    });

    test('a wild ball is caught by any color and scores double', () {
      final Round round = Round(config: calm);
      round.spawn(color: ObjectColor.red, kind: ObjectKind.wild);
      final Landing l = land(round, ObjectColor.yellow);
      expect(l.correct, isTrue);
      expect(l.pointsAwarded, 20);
    });

    test('a bomb is defused on any other color and explodes on its own', () {
      final Round round = Round(config: calm);
      round.spawn(color: ObjectColor.red);
      land(round, ObjectColor.red);
      round.spawn(color: ObjectColor.blue, kind: ObjectKind.bomb);
      final Landing safe = land(round, ObjectColor.yellow);
      expect(safe.defused, isTrue);
      expect(round.bombsDodged, 1);
      expect(round.combo, 1, reason: 'defusing leaves the combo alone');
      expect(round.score, 10 + calm.dodgePoints);
      round.spawn(color: ObjectColor.blue, kind: ObjectKind.bomb);
      final Landing boom = land(round, ObjectColor.blue);
      expect(boom.correct, isFalse);
      expect(round.lastEvent, RoundEvent.bomb);
      expect(round.toResult().livesLostToBombs, 1);
    });

    test('a chameleon changes color partway down', () {
      final Round round = Round(config: calm, random: Random(4));
      final Ball ball = round.spawn(
        color: ObjectColor.red,
        kind: ObjectKind.chameleon,
      )!;
      final ObjectColor next = ball.alternateColor!;
      expect(next, isNot(ObjectColor.red));
      round.tick(calm.chameleonSwitchAt / calm.fallSpeed + 0.05);
      expect(ball.switched, isTrue);
      expect(ball.color, next);
      expect(land(round, next).correct, isTrue);
    });

    test('a coin ball pays a coin', () {
      final Round round = Round(config: calm);
      round.spawn(color: ObjectColor.blue, kind: ObjectKind.coin);
      land(round, ObjectColor.blue);
      expect(round.coinsCollected, 1);
    });

    test('three lives of wrong colors end the round', () {
      final Round round = Round(config: calm);
      for (var i = 0; i < 3; i++) {
        round.spawn(color: ObjectColor.red);
        land(round, ObjectColor.blue);
      }
      expect(round.isGameOver, isTrue);
      expect(round.turn(clockwise: true), isFalse);
      expect(round.continueOnce(), isTrue);
      expect(round.lives, 1);
      expect(round.continueOnce(), isFalse);
    });
  });

  group('fairness', () {
    test('every wave can be caught with one ring position', () {
      for (var seed = 0; seed < 60; seed++) {
        // Force a wave through the spawn clock.
        final Round waves = Round(
          random: Random(seed),
          config: const RoundConfig(
            spawnInterval: 0.2,
            openingColors: 5,
            openingLanes: 3,
            waveChance: 1,
            laneSpeedFactors: <double>[1, 1, 1],
            difficultySteps: <DifficultyStep>[
              DifficultyStep(atSeconds: 0, wave: 3),
            ],
          ),
          knownNovelties: <String>{'wave_3'},
        )..begin();
        waves.objects.clear();
        waves.tick(0.21);
        final List<Ball> group = waves.objects
            .where((Ball b) => b.position < 0.1)
            .toList();
        expect(group.length, greaterThanOrEqualTo(2));
        final bool solvable = List<int>.generate(5, (int r) => r).any(
          (int r) => group.every((Ball b) => waves.catches(b, atRotation: r)),
        );
        expect(solvable, isTrue, reason: 'seed $seed');
      }
    });

    test('balls landing together on different spokes never conflict', () {
      for (var seed = 0; seed < 40; seed++) {
        final Round round = Round(
          random: Random(seed),
          config: const RoundConfig(
            spawnInterval: 1000,
            openingColors: 5,
            openingLanes: 2,
            laneSpeedFactors: <double>[1, 1],
            difficultySteps: <DifficultyStep>[],
          ),
        );
        final Ball a = round.spawn(lane: 0, position: 0.5)!;
        final Ball b = round.spawn(lane: 1, position: 0.5)!;
        final bool solvable = List<int>.generate(5, (int r) => r).any(
          (int r) =>
              round.catches(a, atRotation: r) &&
              round.catches(b, atRotation: r),
        );
        expect(solvable, isTrue, reason: 'seed $seed');
      }
    });

    test('spokes point at different slots', () {
      for (var colors = 3; colors <= 5; colors++) {
        for (var lanes = 1; lanes <= maxLanes; lanes++) {
          final Round round = Round(
            config: RoundConfig(
              openingColors: colors,
              openingLanes: lanes,
              difficultySteps: const <DifficultyStep>[],
            ),
          );
          final Set<int> slots = <int>{
            for (var i = 0; i < lanes; i++) round.laneSlot(i),
          };
          expect(slots.length, lanes);
          expect(round.laneSlot(0), 0);
        }
      }
    });

    test('the schedule adds every color before a second spoke', () {
      var colors = 3;
      for (final DifficultyStep step in defaultDifficultySteps) {
        if (step.colors != null) {
          colors = step.colors!;
        }
        if (step.lanes != null) {
          expect(colors, ObjectColor.values.length);
        }
      }
    });

    test('novelties arrive one at a time, never together', () {
      final Round round = Round(
        config: const RoundConfig(
          pace: PaceConfig(adaptive: true, headStartSeconds: 200),
        ),
        knownNovelties: <String>{},
      )..begin();
      final List<double> times = <double>[];
      var seen = 0;
      for (var i = 0; i < 60 * 120 && !round.isGameOver; i++) {
        round.objects.clear();
        round.tick(1 / 60);
        if (round.unlockSerial != seen) {
          seen = round.unlockSerial;
          times.add(round.elapsed);
        }
      }
      expect(times.length, greaterThan(3));
      for (var i = 1; i < times.length; i++) {
        expect(
          times[i] - times[i - 1],
          greaterThanOrEqualTo(round.config.noveltyGap - 0.05),
        );
      }
    });

    test('speed keeps rising with no ceiling', () {
      final Round round = Round(config: calm)..begin();
      final double start = round.fallSpeed;
      for (var i = 0; i < 400 * 10; i++) {
        round.objects.clear();
        round.tick(0.1);
      }
      expect(round.fallSpeed, greaterThan(start * 2.5));
    });
  });

  group('swaps', () {
    test('two segments trade places after a warning', () {
      final Round round = Round(
        random: Random(2),
        config: const RoundConfig(
          spawnInterval: 1000,
          openingColors: 4,
          firstSwapDelay: 1,
          difficultySteps: <DifficultyStep>[
            DifficultyStep(atSeconds: 0, swaps: true),
          ],
        ),
        knownNovelties: <String>{'swaps'},
      )..begin();
      final List<ObjectColor> before = round.ringOrder;
      for (var i = 0; i < 60 * 12 && round.pendingSwap == null; i++) {
        round.objects.clear();
        round.tick(1 / 60);
      }
      final (ObjectColor, ObjectColor)? pending = round.pendingSwap;
      expect(pending, isNotNull);
      expect(round.swapWarningSerial, 1);
      expect(round.ringOrder, before);
      for (var i = 0; i < 60 * 3 && round.swapSerial == 0; i++) {
        round.objects.clear();
        round.tick(1 / 60);
      }
      expect(round.swapSerial, 1);
      final List<ObjectColor> after = round.ringOrder;
      expect(after.indexOf(pending!.$1), before.indexOf(pending.$2));
      expect(after.indexOf(pending.$2), before.indexOf(pending.$1));
    });
  });

  group('ring layout', () {
    test('the ring and every spoke fit in common phone sizes', () {
      for (final (double w, double h) in <(double, double)>[
        (360, 560),
        (390, 700),
        (430, 800),
        (820, 1000),
      ]) {
        for (var lanes = 1; lanes <= 3; lanes++) {
          final RingLayout layout = RingLayout(
            w,
            h,
            segments: 5,
            slots: <int>[0, 3, 2].sublist(0, lanes),
          );
          expect(layout.spokeLength, greaterThan(layout.ballSize));
          for (var lane = 0; lane < lanes; lane++) {
            final Offset start = layout.ballCenter(lane, 0);
            expect(start.dx, inInclusiveRange(0, w));
            expect(start.dy, inInclusiveRange(0, h));
          }
          expect(layout.center.dy - layout.outerRadius, greaterThan(0));
          expect(layout.center.dy + layout.outerRadius, lessThan(h));
        }
      }
    });

    test('a ball lands on the ring edge', () {
      final RingLayout layout = RingLayout(400, 700);
      final Offset end = layout.ballCenter(0, 1);
      expect(
        (layout.center - end).distance,
        closeTo(layout.outerRadius + layout.ballSize / 2, 1e-6),
      );
    });
  });
}

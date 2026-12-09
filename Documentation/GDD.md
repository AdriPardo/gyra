# GYRA — Game Design Document

**Tagline:** Spin the ring. Catch the color. / Gira el aro. Atrapa el color.
**Platforms:** iOS and Android (phones and tablets), portrait, one-handed.
**Engine:** Flutter for screens, Flame for the playfield.

## 1. The toy

A ring split into colored segments sits on the screen. Colored balls fall down
spokes toward it. Each ball lands on whatever segment faces its spoke at that
moment. A tap on the right half of the screen turns the ring one segment
clockwise; a tap on the left half turns it back. Put the right color under
every ball.

Every color also carries a symbol (circle, square, triangle, cross, star), so
the game never depends on hue alone.

## 2. Core loop

1. A ball appears at the outer end of a spoke and falls toward the ring.
2. The player turns the ring so the ball's color faces that spoke.
3. Right color: points, combo +1. Turned into place in the last 30 % of the
   fall: **CLUTCH** bonus (+5 base points).
4. Wrong color: one life lost, combo cleared. A second wrong landing within
   1.2 s of a lost life costs no extra life (one slip, one life).
5. Three lives. At zero the round ends; results, coins, XP, missions.

Combo multipliers: ×2 at 5, ×3 at 10, ×4 at 20. Every 15 in a row: 6 s of
fever, points doubled.

## 3. Difficulty

Speed rises forever (×1.5 at 100 s, ×2 at 200 s of schedule), and the gap
between balls shrinks to a floor of 0.42 s. New things arrive **one at a time**,
each at least 8 s of play after the previous one, and the first time ever with
a freeze and a banner:

| Time | Novelty |
|---|---|
| 16 s | 4th color (green) |
| 30 s | Rainbow balls: any color catches them, double points |
| 46 s | 5th color (purple) |
| 62 s | 2nd spoke, from below: one turn moves both sides |
| 80 s | Bombs: must land on any color **except** their own |
| 98 s | Coin balls |
| 116 s | Chameleons: change color halfway down |
| 134 s | Waves of 2 balls at once |
| 156 s | Ring colors swap places (warned 2.4 s before) |
| 182 s | 3rd spoke |
| 212 s | Waves of 3 |

All colors join before the second spoke, so spokes never move once there are
several. Fairness rules: a wave always has a ring position that catches all of
it, and two balls on different spokes landing within 0.3 s of each other
always share one.

Adaptive pace (from Tangle): good players run the schedule faster and start at
the speed they already handle; after a mistake the fall eases off for a few
seconds. The daily run is fixed and the same for everybody.

## 4. Meta (kept from Tangle)

Levels and titles, tiered achievements, 3 daily + weekly missions, 7-day daily
reward with streak, daily run, round challenges, boosters (extra life, slow
motion), a shop with high prices and many themes, ball skins, rings and
backdrops, a deal of the day, weekly leagues and rankings (Firebase), Google
and Apple sign-in with cloud save, AdMob (continue after game over, double
coins, interstitials between rounds with a frequency cap), in-app purchases
(coin packs, starter pack, booster crate, remove ads), animated splash with the
permission cards, local and push notifications, Spanish and English.

## 5. Balance check

`dart run tool/simulate.dart` plays 40 rounds with four bot skill levels. On
the current numbers a beginner bot lasts about 2.5 minutes (≈7,500 points) and
a strong one 6 to 8 minutes (≈40,000 to 60,000), the same scale as Tangle, so
the coin and achievement tables carry over.

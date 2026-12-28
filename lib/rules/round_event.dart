/// What the latest resolved action was. Ignored presses do not change it.
///
/// [dodged] is a bomb defused on another color. [bomb] is a bomb that met
/// its own color. [wrong] is a ball on the wrong segment.
enum RoundEvent { none, correct, wrong, miss, gameOver, dodged, bomb }

/// Something new the difficulty schedule just added to the round.
enum RoundUnlock { none, color, lane, wave, kind, swap }

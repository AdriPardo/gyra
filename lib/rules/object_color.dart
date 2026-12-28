/// Colors the ring can carry.
///
/// Declaration order is the order the segments join the ring. A round starts
/// with the first three and adds the rest through its difficulty schedule,
/// one at a time.
enum ObjectColor { red, blue, yellow, green, purple }

/// What a falling ball asks of the player, on top of its color.
///
/// - [normal]: it must land on the segment of its color.
/// - [wild]: any segment is right and it scores double.
/// - [bomb]: it must NOT land on its own color. Any other segment defuses it.
/// - [chameleon]: switches to another color halfway down its spoke.
/// - [coin]: a normal ball that also drops one coin when caught.
enum ObjectKind { normal, wild, bomb, chameleon, coin }

import 'package:flutter/foundation.dart';

/// A point between the four implicit surfaces in knot.frag. Keeping all four
/// coefficients lets a second swipe start at the exact shape on screen.
@immutable
class Sculpture {
  const Sculpture(this.knot, this.ribbon, this.stones, this.orbits);
  final double knot;
  final double ribbon;
  final double stones;
  final double orbits;

  List<double> get weights => [knot, ribbon, stones, orbits];

  static const forms = [
    Sculpture(1, 0, 0, 0),
    Sculpture(0, 1, 0, 0),
    Sculpture(0, 0, 1, 0),
    Sculpture(0, 0, 0, 1),
  ];

  static const labels = [
    'Glass trefoil knot',
    'Folded aurora ribbon',
    'Suspended glass river stones',
    'Glass armillary sphere',
  ];

  Sculpture toward(Sculpture target, double t) {
    if (t >= 1 || identical(this, target)) return target;
    if (t <= 0) return this;
    return Sculpture(
      knot + (target.knot - knot) * t,
      ribbon + (target.ribbon - ribbon) * t,
      stones + (target.stones - stones) * t,
      orbits + (target.orbits - orbits) * t,
    );
  }
}

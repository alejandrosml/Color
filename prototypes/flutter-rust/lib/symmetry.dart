// SPDX-License-Identifier: MIT
// The magics that draw a trait several times at once: « Miroir » (Color
// 1.1), and since Color 1.5 « Rosace » and « Tourbillon », which repeat it
// around the middle of the sheet as a kaleidoscope does. Each copy is a
// trait of its own, all drawn as one gesture for Annuler.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'studio_tool.dart';

/// One copy of a trait: the matrix that takes the trait to it, as the two
/// lines of `x' = a·x + c·y + e`, `y' = b·x + d·y + f`.
@immutable
class SymmetryCopy {
  const SymmetryCopy(this.a, this.b, this.c, this.d, this.e, this.f);

  /// Around ([x], [y]): the left and the right exchanged first when
  /// [mirrored], then turned by [angle].
  factory SymmetryCopy.around(
    double x,
    double y, {
    double angle = 0,
    bool mirrored = false,
  }) {
    final cos = math.cos(angle), sin = math.sin(angle);
    final side = mirrored ? -1.0 : 1.0;
    final a = cos * side, b = sin * side;
    return SymmetryCopy(
      a,
      b,
      -sin,
      cos,
      x - a * x + sin * y,
      y - b * x - cos * y,
    );
  }

  final double a, b, c, d, e, f;

  double x(double x, double y) => a * x + c * y + e;
  double y(double x, double y) => b * x + d * y + f;

  /// The same, as a canvas takes it.
  Float64List get matrix => Float64List.fromList([
    a, b, 0, 0, //
    c, d, 0, 0, //
    0, 0, 1, 0, //
    e, f, 0, 1, //
  ]);
}

/// The copies that [magic] adds to a trait on a sheet of [width] by
/// [height]; none for a magic that draws once.
List<SymmetryCopy> symmetryOf(Magic magic, double width, double height) {
  final x = width / 2, y = height / 2;
  return switch (magic) {
    // Its middle is a line, not a point: the height of the sheet is kept.
    Magic.mirror => [SymmetryCopy(-1, 0, 0, 1, width, 0)],
    // Six petals, each with its mirror: a snowflake, a flower.
    Magic.rosette => [
      for (var petal = 0; petal < 6; petal++)
        for (final mirrored in [false, true])
          if (petal > 0 || mirrored)
            SymmetryCopy.around(
              x,
              y,
              angle: petal * math.pi / 3,
              mirrored: mirrored,
            ),
    ],
    // Eight turns, all the same way round.
    Magic.swirl => [
      for (var turn = 1; turn < 8; turn++)
        SymmetryCopy.around(x, y, angle: turn * math.pi / 4),
    ],
    _ => const [],
  };
}

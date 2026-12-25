// SPDX-License-Identifier: MIT
// The papers that « Nouveau » offers (Color 1.5): white as ever, squares,
// lines, dots, staves, wrapping paper and a black sheet. A pattern is a
// locked layer that the core prints under the drawing (src/paper/patterns.rs
// of the core): the eraser passes over it, and the paint pot does not see it.
import 'package:flutter/rendering.dart';

import 'language.dart';

enum SheetPaper {
  white('Blanc', 0xffffff, 0),
  squares('Carreaux', 0xffffff, 1),
  lines('Lignes', 0xffffff, 2),
  dots('Points', 0xffffff, 3),
  music('Musique', 0xffffff, 4),
  kraft('Kraft', 0xd3ab78, 0),
  black('Noir', 0x23262b, 0);

  const SheetPaper(this.frenchLabel, this.rgb, this.pattern);
  final String frenchLabel;
  String get label => tr(frenchLabel);

  /// The colour of the sheet, 0xRRGGBB.
  final int rgb;

  /// What the core prints on it, 0 for nothing.
  final int pattern;
}

/// The paper as a small sample of itself, for the button that chooses it: a
/// few of its lines, wide enough apart to be seen.
class SheetPaperSample extends CustomPainter {
  const SheetPaperSample(this.paper);
  final SheetPaper paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color(0xff000000 | paper.rgb),
    );
    Paint pen(int rgb, double width) => Paint()
      ..color = Color(0xff000000 | rgb)
      ..strokeWidth = width;
    void across(double y, Paint pen, [double margin = 0]) =>
        canvas.drawLine(Offset(margin, y), Offset(size.width - margin, y), pen);
    void down(double x, Paint pen) =>
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), pen);
    switch (paper) {
      case SheetPaper.white || SheetPaper.kraft || SheetPaper.black:
        break;
      case SheetPaper.squares:
        final blue = pen(0x9fc0d9, 1);
        for (var x = 9.0; x < size.width; x += 9) {
          down(x, blue);
        }
        for (var y = 9.0; y < size.height; y += 9) {
          across(y, blue);
        }
      case SheetPaper.lines:
        final light = pen(0xc3d6e6, 1);
        final strong = pen(0x7f84c2, 1.4);
        for (var n = 1; n * 4.5 < size.height; n++) {
          across(n * 4.5, n % 3 == 0 ? strong : light);
        }
        down(13, pen(0xe58a93, 1.6));
      case SheetPaper.dots:
        final dot = Paint()..color = const Color(0xff8b9ba8);
        for (var y = 7.0; y < size.height; y += 9) {
          for (var x = 7.0; x < size.width; x += 9) {
            canvas.drawCircle(Offset(x, y), 1.2, dot);
          }
        }
      case SheetPaper.music:
        final line = pen(0x7d8b98, 1);
        for (var y = size.height / 2 - 8; y <= size.height / 2 + 8; y += 4) {
          across(y, line, 5);
        }
        canvas.drawCircle(
          Offset(size.width * .4, size.height / 2 + 2),
          2.6,
          Paint()..color = const Color(0xff293d4b),
        );
        canvas.drawLine(
          Offset(size.width * .4 + 2.2, size.height / 2 + 2),
          Offset(size.width * .4 + 2.2, size.height / 2 - 11),
          pen(0x293d4b, 1.4),
        );
    }
  }

  @override
  bool shouldRepaint(SheetPaperSample old) => old.paper != paper;
}

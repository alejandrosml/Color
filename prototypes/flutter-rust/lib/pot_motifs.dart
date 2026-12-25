// SPDX-License-Identifier: MIT
// The patterns of the paint pot (Color 1.5): the same tiles as the core
// writes in its SVG export (src/motifs.rs), repeated from the top-left corner
// of an object's box. pot_motifs_test.dart compares the two.
import 'dart:math' as math;
import 'dart:ui';

/// The side of a tile, in units of the sheet.
const double motifTile = 40;

/// The outline of each tile, as the data of an SVG path (M, L, C, Z), in the
/// order of GradientKind from its stripes on.
const motifOutlines = <String>[
  'M 0 0 L 20 0 L 0 20 Z M 40 0 L 40 20 L 20 40 L 0 40 Z',
  'M 16 10 C 16 13.3 13.3 16 10 16 C 6.7 16 4 13.3 4 10 C 4 6.7 6.7 4 10 4 '
      'C 13.3 4 16 6.7 16 10 Z M 36 30 C 36 33.3 33.3 36 30 36 '
      'C 26.7 36 24 33.3 24 30 C 24 26.7 26.7 24 30 24 '
      'C 33.3 24 36 26.7 36 30 Z',
  'M 0 0 L 20 0 L 20 20 L 0 20 Z M 20 20 L 40 20 L 40 40 L 20 40 Z',
  'M 20 6 L 24.1 14.6 L 33.5 15.8 L 26.6 22.4 L 28.3 31.7 L 20 27.1 '
      'L 11.7 31.7 L 13.4 22.4 L 6.5 15.8 L 15.9 14.6 Z',
  'M 20 33 C 6 23 7 9 14 9 C 17.5 9 20 12 20 14.5 C 20 12 22.5 9 26 9 '
      'C 33 9 34 23 20 33 Z',
  'M 0 6 C 7 0.5 13 0.5 20 6 C 27 11.5 33 11.5 40 6 L 40 15 '
      'C 33 20.5 27 20.5 20 15 C 13 9.5 7 9.5 0 15 Z M 0 26 '
      'C 7 20.5 13 20.5 20 26 C 27 31.5 33 31.5 40 26 L 40 35 '
      'C 33 40.5 27 40.5 20 35 C 13 29.5 7 29.5 0 35 Z',
];

/// More tiles than this in one box — two hundred a side, seven times the
/// sheets of Color — are not painted: the ground alone is.
const _mostTiles = 40000;

final _tiles = <int, Path>{};

Path _tile(int motif) => _tiles[motif] ??= () {
  final path = Path();
  final words = motifOutlines[motif].split(' ');
  var at = 0;
  double next() => double.parse(words[at++]);
  while (at < words.length) {
    switch (words[at++]) {
      case 'M':
        path.moveTo(next(), next());
      case 'L':
        path.lineTo(next(), next());
      case 'C':
        path.cubicTo(next(), next(), next(), next(), next(), next());
      case 'Z':
        path.close();
      case final word:
        throw FormatException('Un motif ne se lit pas.', word);
    }
  }
  return path;
}();

/// The tiles of [motif] over [box], as one path: where two of them touch, no
/// seam shows. To be painted inside the shape, which clips it.
Path motifOver(int motif, Rect box) {
  final path = Path();
  final columns = (box.width / motifTile).ceil();
  final rows = (box.height / motifTile).ceil();
  if (columns * rows > _mostTiles) return path;
  // A row, then the rows: a tenth of the calls of a tile at a time.
  final row = Path();
  for (var column = 0; column < columns; column++) {
    row.addPath(_tile(motif), Offset(column * motifTile, 0));
  }
  for (var index = 0; index < rows; index++) {
    path.addPath(row, box.topLeft + Offset(0, index * motifTile));
  }
  return path;
}

/// The ground on which a pattern of the colour [rgb] is seen: the same
/// colour, much paler; a grey-blue under white.
int motifGround(int rgb) {
  int channel(int shift) => (rgb >> shift) & 0xff;
  final channels = [channel(16), channel(8), channel(0)];
  if (channels.reduce(math.min) > 0xe6) return 0xb9cbdc;
  final [r, g, b] = [
    for (final value in channels) (value + (255 - value) * .74).round(),
  ];
  return r << 16 | g << 8 | b;
}

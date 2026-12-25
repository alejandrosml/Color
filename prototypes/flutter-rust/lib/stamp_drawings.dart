// SPDX-License-Identifier: MIT
// The drawings of the stamps that a child made (« Mes tampons », Color 1.5),
// by number, as long as Color is open: a sheet of this session names one by
// its number, where the core keeps the drawing itself. Without a word of
// Flutter: the bridge to the core is also run by Dart alone.

/// What the core calls a stamp that carries its own drawing: EP_OWN_STAMP.
const ownStampParam = 0xffffffff;

/// The longest drawing of such a stamp, in bytes: MAX_DRAWING_BYTES.
const maxStampDrawing = 16384;

/// The number of the first stamp of one's own, for this session: the numbers
/// below are those of the catalogue.
const firstOwnStamp = 1 << 24;

final _drawings = <String>[];
final _numbers = <String, int>{};

/// The number that stands for [drawing] as long as Color is open: the same
/// drawing always has the same.
int ownStampNumber(String drawing) => _numbers.putIfAbsent(drawing, () {
  _drawings.add(drawing);
  return firstOwnStamp + _drawings.length - 1;
});

/// The drawing of the stamp [number], in the words of the catalogue of the
/// core; null for a stamp of the catalogue, or one never seen.
String? ownStampDrawing(int number) =>
    number >= firstOwnStamp && number - firstOwnStamp < _drawings.length
    ? _drawings[number - firstOwnStamp]
    : null;

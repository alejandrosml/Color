// SPDX-License-Identifier: MIT
// « Mes tampons » (Color 1.5): what is drawn on the sheet, without its paper
// nor its picture, becomes a stamp. It is painted once, as it is seen, and
// the core makes layers of it (src/fill/coloring/own_stamp.rs).
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'document_renderer.dart';
import 'rust_document.dart';

/// The largest side of the picture that the core looks at: five pixels for
/// each unit of the grid of a stamp.
const stampPictureSide = 500;

/// The drawing of a stamp made of [document], in the words of the catalogue
/// of the core; null when nothing is drawn. Throws [PictureTooBusy] for a
/// drawing with too much in it.
Future<String?> stampDrawingOf(
  RustDocument document, {
  String? libraryPath,
}) async {
  final elements = [
    for (final index in document.paintOrder)
      // The lines of the paper are not the child's.
      if (!document.isPaperPattern(index))
        RenderedElement(document.strokes[index]),
  ];
  ui.Rect? drawn;
  for (final element in elements) {
    final bounds = element.paintBounds;
    drawn = drawn?.expandToInclude(bounds) ?? bounds;
  }
  final paperRgb = document.paperRgb;
  final shown = drawn?.intersect(
    ui.Rect.fromLTWH(
      0,
      0,
      document.width.toDouble(),
      document.height.toDouble(),
    ),
  );
  if (shown == null || shown.width < 1 || shown.height < 1) return null;
  final scale = math.min(4, stampPictureSide / shown.longestSide).toDouble();
  final width = (shown.width * scale).ceil().clamp(8, stampPictureSide);
  final height = (shown.height * scale).ceil().clamp(8, stampPictureSide);
  final recorder = ui.PictureRecorder();
  ui.Picture? picture;
  ui.Image? image;
  try {
    final canvas = ui.Canvas(recorder)
      ..scale(scale)
      ..translate(-shown.left, -shown.top);
    for (final element in elements) {
      element.paint(canvas);
    }
    picture = recorder.endRecording();
    image = await picture.toImage(width, height);
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    if (data == null) {
      throw StateError('Le moteur n’a pas pu lire le dessin.');
    }
    return await RustDocument.stampFromPicture(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      width: width,
      height: height,
      paperRgb: paperRgb,
      libraryPath: libraryPath,
    );
  } finally {
    image?.dispose();
    picture?.dispose();
    if (recorder.isRecording) recorder.endRecording().dispose();
  }
}

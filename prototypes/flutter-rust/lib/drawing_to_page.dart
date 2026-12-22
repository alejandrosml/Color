// SPDX-License-Identifier: MIT
// « Mon coloriage » (Color 1.5): the drawing of a child becomes a page to
// colour, for a brother, a class or herself. The drawing is painted once, as
// it is seen, and the core finds its lines (src/fill/coloring.rs).
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'document_renderer.dart';
import 'rust_document.dart';

/// The most pixels of the picture that the core looks at: a pixel and a half
/// a unit on the sheet of Color, so that a line of the finest pen is seen.
const maxPagePixels = 2400000;

/// The size of the picture of a sheet of [width] × [height] units: two
/// pixels a unit, less for a large sheet.
(int, int) pagePictureSize(int width, int height) {
  final scale = math.min(
    math.min(2.0, 4096 / math.max(width, height)),
    math.sqrt(maxPagePixels / (width * height)),
  );
  return (
    (width * scale).round().clamp(1, 4096),
    (height * scale).round().clamp(1, 4096),
  );
}

// A pattern or a gradient of the paint pot is paint, not lines: its shape
// alone is drawn.
StrokeData _ofOneColour(StrokeData object) => !object.look.hasGradient
    ? object
    : StrokeData(
        object.points,
        object.rgb,
        object.width,
        kind: object.kind,
        fillRgb: object.fillRgb,
        look: object.look.withGradient(GradientKind.none),
        rings: object.rings,
        holes: object.holes,
      );

/// The colouring page of [document], seen over [background]: a new document,
/// the caller's; null when there is nothing on the sheet to draw a line
/// around. Throws [PictureTooBusy] for a drawing with too much in it.
Future<RustDocument?> colouringPageOf(
  RustDocument document, {
  ui.Image? background,
  String? libraryPath,
}) async {
  final (width, height) = (document.width, document.height);
  final paperRgb = document.paperRgb;
  final (pixelsWide, pixelsHigh) = pagePictureSize(width, height);
  final recorder = ui.PictureRecorder();
  ui.Picture? picture;
  ui.Image? image;
  try {
    final canvas = ui.Canvas(recorder);
    canvas.scale(pixelsWide / width, pixelsHigh / height);
    final paper = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    canvas.drawRect(paper, ui.Paint()..color = ui.Color(0xff000000 | paperRgb));
    if (background != null) {
      canvas.drawImageRect(
        background,
        ui.Rect.fromLTWH(
          0,
          0,
          background.width.toDouble(),
          background.height.toDouble(),
        ),
        paper,
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
    }
    // The lines of the paper are not the child's.
    for (final index in document.paintOrder) {
      if (document.isPaperPattern(index)) continue;
      RenderedElement(_ofOneColour(document.strokes[index])).paint(canvas);
    }
    picture = recorder.endRecording();
    image = await picture.toImage(pixelsWide, pixelsHigh);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) {
      throw StateError('Le moteur n’a pas pu lire le dessin.');
    }
    return await RustDocument.fromPicture(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      width: pixelsWide,
      height: pixelsHigh,
      sheetWidth: width,
      sheetHeight: height,
      paperRgb: paperRgb,
      libraryPath: libraryPath,
    );
  } finally {
    image?.dispose();
    picture?.dispose();
    if (recorder.isRecording) recorder.endRecording().dispose();
  }
}

// SPDX-License-Identifier: MIT
// The drawing of the sheet kept as images: F-01 and F-04 of the retrospective
// of October 2026. Impeller keeps no rasterized picture from one frame to the
// next, so a sheet painted element by element costs, at every frame, as much
// as its drawing is large, and a child drawing over a big drawing feels it.
// What does not change while a pointer moves is rasterized once, here, into
// images of the size of the sheet on the screen; every frame then draws those
// images and what moves between them, whatever the size of the drawing.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'baked_pictures.dart';
import 'document_renderer.dart';
import 'viewport.dart';

/// The largest side of an image kept here, in pixels of the screen: what
/// the graphics processors that run Color accept. A sheet larger than that
/// on the screen is painted element by element, as without images.
const int maxSheetImageSide = 8192;

/// The shadow under the sheet, as the studio and the film paint it.
const Color sheetShadow = Color(0x3323402c);

/// The sheet before any element, in the area of [size]: its shadow, its
/// paper and, in the units of the drawing, its image. Leaves [canvas] in
/// those units, clipped to the sheet: two restores close what this opens.
void paintSheetBase(
  Canvas canvas,
  Size size,
  DocumentViewport viewport, {
  required int paperRgb,
  required ui.Image? background,
}) {
  canvas.save();
  canvas.clipRect(Offset.zero & size);
  final rect = Rect.fromLTWH(
    viewport.left,
    viewport.top,
    viewport.width,
    viewport.height,
  );
  canvas.drawShadow(Path()..addRect(rect), sheetShadow, 5, true);
  canvas.drawRect(rect, Paint()..color = Color(0xff000000 | paperRgb));
  _enterUnits(canvas, viewport);
  if (background != null) {
    canvas.drawImageRect(
      background,
      Rect.fromLTWH(
        0,
        0,
        background.width.toDouble(),
        background.height.toDouble(),
      ),
      Rect.fromLTWH(0, 0, viewport.documentWidth, viewport.documentHeight),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
}

/// The units of the drawing in the area of [size], clipped to the area and
/// to the sheet, as [paintSheetBase] leaves them: two restores close them.
void enterSheetUnits(Canvas canvas, Size size, DocumentViewport viewport) {
  canvas.save();
  canvas.clipRect(Offset.zero & size);
  _enterUnits(canvas, viewport);
}

void _enterUnits(Canvas canvas, DocumentViewport viewport) {
  canvas.save();
  canvas.translate(viewport.left, viewport.top);
  canvas.scale(viewport.scale);
  canvas.clipRect(
    Rect.fromLTWH(0, 0, viewport.documentWidth, viewport.documentHeight),
  );
}

/// What [draw] paints, as an image of [width] by [height] pixels: made at
/// once, rasterized by the engine before it is first drawn.
ui.Image rasterizeSheet(int width, int height, void Function(Canvas) draw) {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(width, height);
  } finally {
    picture.dispose();
  }
}

/// Copies [image] exactly where it lies, pixel for pixel, as the first
/// thing of an image of the same size that adds to it.
void copySheetImage(Canvas canvas, ui.Image image) => canvas.drawImage(
  image,
  Offset.zero,
  Paint()
    ..blendMode = BlendMode.src
    ..filterQuality = FilterQuality.none,
);

/// Draws [image], made at [pixelRatio] pixels of the screen per logical
/// pixel with its first pixel at [left], [top], exactly on the pixels of
/// the screen it was made for.
void drawSheetImage(
  Canvas canvas,
  ui.Image image,
  double pixelRatio, {
  int left = 0,
  int top = 0,
}) {
  canvas.save();
  canvas.scale(1 / pixelRatio);
  canvas.drawImage(
    image,
    Offset(left.toDouble(), top.toDouble()),
    Paint()..filterQuality = FilterQuality.none,
  );
  canvas.restore();
}

/// One view of the sheet in an area: its size, the pixels of the screen per
/// logical pixel, and where the drawing lies.
@immutable
final class _View {
  _View(this.size, this.pixelRatio, DocumentViewport viewport)
    : left = viewport.left,
      top = viewport.top,
      scale = viewport.scale,
      documentWidth = viewport.documentWidth,
      documentHeight = viewport.documentHeight,
      width = (size.width * pixelRatio).ceil(),
      height = (size.height * pixelRatio).ceil();

  final Size size;
  final double pixelRatio;
  final double left;
  final double top;
  final double scale;
  final double documentWidth;
  final double documentHeight;

  /// The area in pixels of the screen.
  final int width;
  final int height;

  /// Images of this view can be made: neither empty nor too large.
  bool get fits =>
      pixelRatio > 0 &&
      pixelRatio.isFinite &&
      width > 0 &&
      height > 0 &&
      width <= maxSheetImageSide &&
      height <= maxSheetImageSide;

  /// Where the sheet lies, in logical pixels of the area.
  Rect get sheet =>
      Rect.fromLTWH(left, top, documentWidth * scale, documentHeight * scale);

  /// Part of the sheet lies outside the area.
  bool get cutsSheet {
    final sheet = this.sheet;
    return sheet.left < 0 ||
        sheet.top < 0 ||
        sheet.right > size.width ||
        sheet.bottom > size.height;
  }

  @override
  bool operator ==(Object other) =>
      other is _View &&
      other.size == size &&
      other.pixelRatio == pixelRatio &&
      other.left == left &&
      other.top == top &&
      other.scale == scale &&
      other.documentWidth == documentWidth &&
      other.documentHeight == documentHeight;

  @override
  int get hashCode => Object.hash(
    size,
    pixelRatio,
    left,
    top,
    scale,
    documentWidth,
    documentHeight,
  );
}

/// How the elements handed for a frame differ from those of the images:
/// not at all; one added at the top of those under; some that came or went
/// in one part of the sheet, the others in the same order ([SheetImages]
/// repaints that part alone, Color 1.4); anything else.
enum _Change { none, added, local, other }

/// The images of the sheet of the studio, for its painter. Two of them:
/// under, everything painted before what is drawn — the shadow, the paper,
/// the image of the sheet and the elements under it — over the whole area,
/// exactly as painted there; over, the elements above, on a transparent
/// ground, over the part of the area where the sheet lies. What lies between
/// them is painted at every frame: the trait being drawn, or the element
/// being taken.
///
/// An element added at the top of the elements under — a trait that ends,
/// a shape, a stamp — is drawn onto the image under, alone. Elements that
/// change in one part of the sheet — a pass of the eraser, Annuler, a
/// colour, an element moved or taken — have that part of the images
/// painted again, with the elements that cross it (Color 1.4); anything
/// else makes the images again, once. While the view moves (two fingers, a
/// trackpad, the hand), the images are moved and scaled with it, and made
/// again where the gesture ends.
///
/// Owned by the studio, which disposes it.
final class SheetImages {
  ui.Image? _under;
  ui.Image? _over;
  int _overLeft = 0;
  int _overTop = 0;
  _View? _view;

  // What the images hold.
  int? _paperRgb;
  ui.Image? _background;
  List<RenderedElement> _underElements = const [];
  List<RenderedElement> _overElements = const [];

  // What was handed for the last frame: the same lists, the same elements.
  List<RenderedElement>? _strokes;
  List<int>? _paintOrder;
  int _split = -1;
  int _excluded = -1;

  // The whole sheet, small, for a move of the view that brings into sight
  // what the images do not hold: a sheet larger than the area, zoomed out
  // or moved. Made at the first such move, kept for the same elements.
  ui.Image? _whole;
  double _wholePixelsPerUnit = 1;

  // What the eraser changed of the image under, laid over it: a small image
  // for each of its last passes, until there are [_mostPatches] of them.
  final _patches = <(ui.Image, int, int)>[];
  static const _mostPatches = 12;

  /// Images made from nothing, elements added onto the image under, and
  /// parts of the images painted again, by every sheet: what the tests
  /// count.
  @visibleForTesting
  static int debugFullBakes = 0;
  @visibleForTesting
  static int debugAdditions = 0;
  @visibleForTesting
  static int debugRegions = 0;

  // What differs between the elements of the images and those handed, in
  // units of the drawing, for a change that is [_Change.local].
  Rect? _dirty;

  // Where the eraser passed since the last frame, in units of the drawing;
  // null when it did not, or when something else changed as well.
  Rect? _rubbed;
  bool _changedOtherwise = false;

  /// The studio changed the elements since the last frame: with the eraser
  /// alone, that passed inside [rubbed]. Whatever the length of the traits
  /// it touches, only what lies there is then painted again (Color 1.5).
  void changed({Rect? rubbed}) {
    _rested = false;
    if (rubbed == null) {
      _changedOtherwise = true;
      _rubbed = null;
    } else if (!_changedOtherwise) {
      _rubbed = _rubbed?.expandToInclude(rubbed) ?? rubbed;
    }
  }

  // Where the elements that the eraser touched paint, in units of the
  // drawing, since the images were last exact: a smoothed edge may differ
  // there a little from the sheet painted whole, and a gradient by a level,
  // an element with holes being painted apart.
  Rect? _rough;
  bool _rested = false;

  /// The eraser was lifted: at the next frame the elements that it touched
  /// are painted once more, exactly.
  void rested() => _rested = true;

  /// Paints every sheet element by element, as without images: what the
  /// tests compare the images with.
  @visibleForTesting
  static bool debugPaintWithoutImages = false;

  /// Images now held.
  @visibleForTesting
  int get debugImageCount =>
      (_under == null ? 0 : 1) +
      (_over == null ? 0 : 1) +
      (_whole == null ? 0 : 1);

  /// Lets go of every image: they are made again when the sheet is next
  /// painted. For a sheet out of sight, and when memory runs short.
  void drop() {
    _dropViewImages();
    _dropWhole();
    _strokes = null;
    _paintOrder = null;
  }

  void dispose() => drop();

  void _dropViewImages() {
    _under?.dispose();
    _under = null;
    _over?.dispose();
    _over = null;
    _view = null;
    _rough = null;
    _dropPatches();
  }

  void _dropPatches() {
    for (final (image, _, _) in _patches) {
      image.dispose();
    }
    _patches.clear();
  }

  // Lays the patches into the image under: every pixel of a patch is one of
  // the paper, that nothing under it shows through.
  void _layPatches() {
    final under = _under;
    if (under == null || _patches.isEmpty) return;
    _under = rasterizeSheet(under.width, under.height, (canvas) {
      copySheetImage(canvas, under);
      for (final (image, left, top) in _patches) {
        canvas.drawImage(
          image,
          Offset(left.toDouble(), top.toDouble()),
          Paint()
            ..blendMode = BlendMode.src
            ..filterQuality = FilterQuality.none,
        );
      }
    });
    under.dispose();
    _dropPatches();
  }

  void _dropWhole() {
    _whole?.dispose();
    _whole = null;
  }

  /// Paints the sheet in the area of [size]: the elements of [paintOrder],
  /// indices of [strokes], from the bottom up, with what [paintLive]
  /// paints, in the units of the drawing and clipped to the sheet, between
  /// the [split] first ones and the others. [excluded], a place in
  /// [paintOrder], is left out of the images: the element being taken,
  /// which [paintLive] paints where [split] is, its own place.
  ///
  /// False when no image can be made for such an area: the caller paints
  /// the sheet element by element.
  bool paint(
    Canvas canvas,
    Size size, {
    required double pixelRatio,
    required DocumentViewport viewport,
    required bool viewMoving,
    required int paperRgb,
    required ui.Image? background,
    required List<RenderedElement> strokes,
    required List<int> paintOrder,
    required int split,
    int excluded = -1,
    required void Function(Canvas canvas) paintLive,
  }) {
    final view = _View(size, pixelRatio, viewport);
    // While Color starts, an empty sheet is a shadow and a paper: they are
    // painted at once, and the image comes after the studio.
    final early = BakedPictures.waiting.value && paintOrder.isEmpty;
    if (!view.fits || debugPaintWithoutImages || early) {
      drop();
      return false;
    }
    final change = _take(
      strokes,
      paintOrder,
      split,
      excluded,
      paperRgb,
      background,
    );
    final rubbed = _rubbed;
    _rubbed = null;
    _changedOtherwise = false;
    if (change != _Change.none) _dropWhole();
    // Under what is drawn alone: no element lies over it.
    final rubs =
        rubbed != null &&
        !_rested &&
        change == _Change.local &&
        _view == view &&
        _over == null &&
        _overElements.isEmpty;
    // The passes of the eraser join the image under before anything else is
    // done with it.
    final settles = !rubs && (_rested || change != _Change.none);
    if (settles || _view != view) _layPatches();
    final under = _under;
    // An image that the engine could not make, the graphics processor
    // being away, is only known when it is drawn: then the canvas is left
    // as it was found, the sheet is painted without images, and they are
    // made again at the next frame.
    final saved = canvas.getSaveCount();
    try {
      if (change == _Change.added && under != null && _view == view) {
        _under = _addOnto(under, view, viewport, _underElements.last);
        under.dispose();
        debugAdditions++;
      } else if (change == _Change.local &&
          under != null &&
          _view == view &&
          (_over != null) == _overElements.isNotEmpty &&
          (rubs
              ? _repaintRubbed(view, viewport, rubbed)
              : _repaintRegion(view, viewport, _dirty!))) {
        // Only the part of the sheet that changed was painted again.
      } else if (change == _Change.none &&
          under != null &&
          _view != view &&
          viewMoving) {
        _paintMoved(canvas, view, viewport, paintLive);
        return true;
      } else if (change != _Change.none || under == null || _view != view) {
        _bake(view, viewport);
      }
      final rough = _rough;
      if (settles && rough != null) {
        _rough = null;
        _rested = false;
        if (!_repaintRegion(view, viewport, rough)) _bake(view, viewport);
      }
      drawSheetImage(canvas, _under!, pixelRatio);
      for (final (image, left, top) in _patches) {
        drawSheetImage(canvas, image, pixelRatio, left: left, top: top);
      }
      enterSheetUnits(canvas, size, viewport);
      paintLive(canvas);
      canvas
        ..restore()
        ..restore();
      final over = _over;
      if (over != null) {
        drawSheetImage(
          canvas,
          over,
          pixelRatio,
          left: _overLeft,
          top: _overTop,
        );
      }
    } on ui.PictureRasterizationException {
      canvas.restoreToCount(saved);
      drop();
      return false;
    }
    return true;
  }

  // Keeps what is handed for this frame and says how it differs from what
  // the images hold.
  _Change _take(
    List<RenderedElement> strokes,
    List<int> paintOrder,
    int split,
    int excluded,
    int paperRgb,
    ui.Image? background,
  ) {
    final baseSame =
        paperRgb == _paperRgb && identical(background, _background);
    if (baseSame &&
        identical(strokes, _strokes) &&
        identical(paintOrder, _paintOrder) &&
        split == _split &&
        excluded == _excluded) {
      return _Change.none;
    }
    final at = excluded >= 0 ? excluded : split.clamp(0, paintOrder.length);
    final under = <RenderedElement>[
      for (var rank = 0; rank < at; rank++) strokes[paintOrder[rank]],
    ];
    final over = <RenderedElement>[
      for (
        var rank = excluded >= 0 ? at + 1 : at;
        rank < paintOrder.length;
        rank++
      )
        strokes[paintOrder[rank]],
    ];
    var change = !baseSame
        ? _Change.other
        : _sameElements(over, _overElements) &&
              _sameElements(under, _underElements)
        ? _Change.none
        : _sameElements(over, _overElements) &&
              under.length == _underElements.length + 1 &&
              _startsWith(under, _underElements)
        ? _Change.added
        : _Change.other;
    if (change == _Change.other && baseSame) {
      // Elements that came and went, the others in their order: the part
      // of the sheet where they paint.
      final (underKept, underDirty) = _differing(_underElements, under);
      final (overKept, overDirty) = _differing(_overElements, over);
      if (underKept && overKept) {
        final dirty = underDirty == null
            ? overDirty
            : overDirty == null
            ? underDirty
            : underDirty.expandToInclude(overDirty);
        if (dirty != null) {
          change = _Change.local;
          _dirty = dirty;
        }
      }
    }
    _strokes = strokes;
    _paintOrder = paintOrder;
    _split = split;
    _excluded = excluded;
    _paperRgb = paperRgb;
    _background = background;
    _underElements = under;
    _overElements = over;
    return change;
  }

  static bool _sameElements(List<RenderedElement> a, List<RenderedElement> b) =>
      a.length == b.length && _startsWith(a, b);

  // Whether the elements that [before] and [after] share lie in the same
  // order in both, and where those of only one of them paint, in units of
  // the drawing: null when there are none.
  static (bool, Rect?) _differing(
    List<RenderedElement> before,
    List<RenderedElement> after,
  ) {
    final had = Set<RenderedElement>.identity()..addAll(before);
    final has = Set<RenderedElement>.identity()..addAll(after);
    Rect? dirty;
    void add(RenderedElement element) {
      final bounds = element.paintBounds;
      dirty = dirty?.expandToInclude(bounds) ?? bounds;
    }

    var next = 0;
    for (final element in after) {
      if (!had.contains(element)) {
        add(element);
        continue;
      }
      // The next of [before] that [after] keeps must be this one.
      while (next < before.length && !has.contains(before[next])) {
        next++;
      }
      if (next >= before.length || !identical(before[next], element)) {
        return (false, null);
      }
      next++;
    }
    for (final element in before) {
      if (!has.contains(element)) add(element);
    }
    return (true, dirty);
  }

  // Where [dirty], in units of the drawing, lies in the area, on whole
  // pixels of the images; null when it is out of sight.
  Rect? _pixelsOf(_View view, Rect dirty) {
    final ratio = view.pixelRatio;
    final onScreen = Rect.fromLTRB(
      view.left + dirty.left * view.scale,
      view.top + dirty.top * view.scale,
      view.left + dirty.right * view.scale,
      view.top + dirty.bottom * view.scale,
    ).intersect(view.sheet).intersect(Offset.zero & view.size);
    if (onScreen.width <= 0 || onScreen.height <= 0) return null;
    final left = math.max(0, (onScreen.left * ratio).floor());
    final top = math.max(0, (onScreen.top * ratio).floor());
    final right = math.min(view.width, (onScreen.right * ratio).ceil());
    final bottom = math.min(view.height, (onScreen.bottom * ratio).ceil());
    if (right <= left || bottom <= top) return null;
    return Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right.toDouble(),
      bottom.toDouble(),
    );
  }

  // [region], in pixels of the images, in units of the drawing.
  static Rect _unitsOf(_View view, Rect region) {
    final ratio = view.pixelRatio;
    return Rect.fromLTRB(
      (region.left / ratio - view.left) / view.scale,
      (region.top / ratio - view.top) / view.scale,
      (region.right / ratio - view.left) / view.scale,
      (region.bottom / ratio - view.top) / view.scale,
    );
  }

  // Paints again what lies in [rubbed], in units of the drawing, where the
  // eraser passed: an image of that part alone, laid over the image under.
  // A pass of the eraser is small and comes at every sample of the
  // pointer: it costs what lies under it, not the whole area twice as
  // [_repaintRegion] does to give the very pixels of the whole image. A
  // smoothed edge may differ a little from it until the eraser is lifted
  // ([rested]).
  bool _repaintRubbed(_View view, DocumentViewport viewport, Rect rubbed) {
    final touched = _dirty!;
    final dirty = touched.intersect(rubbed);
    final ratio = view.pixelRatio;
    // The edge of what is erased is smoothed over the next pixel.
    final margin = 2 / (ratio * view.scale);
    final region = _pixelsOf(view, dirty.inflate(margin));
    if (region == null) return true;
    final inUnits = _unitsOf(view, region);
    final painted = touched.expandToInclude(inUnits);
    _rough = _rough?.expandToInclude(painted) ?? painted;
    final part = rasterizeSheet(region.width.toInt(), region.height.toInt(), (
      canvas,
    ) {
      canvas.translate(-region.left, -region.top);
      canvas.scale(ratio);
      paintSheetBase(
        canvas,
        view.size,
        viewport,
        paperRgb: _paperRgb!,
        background: _background,
      );
      // What holes are taken out of is painted apart, as large as the
      // element: no larger than this part.
      canvas.clipRect(inUnits, doAntiAlias: false);
      for (final element in _underElements) {
        if (element.mayPaintIn(inUnits)) element.paint(canvas);
      }
      canvas
        ..restore()
        ..restore();
    });
    _patches.add((part, region.left.toInt(), region.top.toInt()));
    // At the edge of the sheet the image under is not opaque: what lies
    // there takes its place, rather than lie over it.
    final sheet = view.sheet;
    final within =
        region.left >= sheet.left * ratio &&
        region.top >= sheet.top * ratio &&
        region.right <= sheet.right * ratio &&
        region.bottom <= sheet.bottom * ratio;
    if (!within || _patches.length >= _mostPatches) _layPatches();
    debugRegions++;
    return true;
  }

  // Paints again the part of the images where [dirty], in units of the
  // drawing, lies: on whole pixels, the base of the sheet and the elements
  // that cross it, as the whole images would be made. False when that part
  // is more than half of the area: the images are then made again whole.
  bool _repaintRegion(_View view, DocumentViewport viewport, Rect dirty) {
    final ratio = view.pixelRatio;
    final region = _pixelsOf(view, dirty);
    if (region == null) return true;
    if (region.width * region.height * 2 > view.width * view.height) {
      return false;
    }
    // The region in units of the drawing: what crosses it is painted.
    final inUnits = _unitsOf(view, region);
    final paperRgb = _paperRgb!;
    final background = _background;
    // The part painted afresh in an image of the whole area, as the
    // whole image is made — the engine smooths an edge by where it lies
    // in what it paints, and a clip or a smaller image would smooth it
    // another way — with only the base and the elements that cross the
    // part; then laid, pixel for pixel, into the image that was.
    ui.Image renewed(
      ui.Image old,
      int width,
      int height,
      Rect part,
      void Function(Canvas canvas) paintPart,
    ) {
      final fresh = rasterizeSheet(width, height, paintPart);
      try {
        return rasterizeSheet(width, height, (canvas) {
          copySheetImage(canvas, old);
          canvas.drawImageRect(
            fresh,
            part,
            part,
            Paint()
              ..blendMode = BlendMode.src
              ..filterQuality = FilterQuality.none,
          );
        });
      } finally {
        fresh.dispose();
      }
    }

    final under = _under!;
    _under = renewed(under, view.width, view.height, region, (canvas) {
      canvas.scale(ratio);
      paintSheetBase(
        canvas,
        view.size,
        viewport,
        paperRgb: paperRgb,
        background: background,
      );
      for (final element in _underElements) {
        if (element.mayPaintIn(inUnits)) element.paint(canvas);
      }
      canvas
        ..restore()
        ..restore();
    });
    under.dispose();
    final over = _over;
    if (over != null) {
      final shift = Offset(-_overLeft.toDouble(), -_overTop.toDouble());
      final part = region
          .shift(shift)
          .intersect(
            Rect.fromLTWH(0, 0, over.width.toDouble(), over.height.toDouble()),
          );
      if (part.width > 0 && part.height > 0) {
        _over = renewed(over, over.width, over.height, part, (canvas) {
          canvas.translate(shift.dx, shift.dy);
          canvas.scale(ratio);
          enterSheetUnits(canvas, view.size, viewport);
          for (final element in _overElements) {
            if (element.mayPaintIn(inUnits)) {
              element.paint(canvas);
            }
          }
          canvas
            ..restore()
            ..restore();
        });
        over.dispose();
      }
    }
    debugRegions++;
    return true;
  }

  static bool _startsWith(List<RenderedElement> a, List<RenderedElement> b) {
    if (a.length < b.length) return false;
    for (var index = 0; index < b.length; index++) {
      if (!identical(a[index], b[index])) return false;
    }
    return true;
  }

  // Makes both images for [view].
  void _bake(_View view, DocumentViewport viewport) {
    _dropViewImages();
    debugFullBakes++;
    _view = view;
    final paperRgb = _paperRgb!;
    final background = _background;
    _under = rasterizeSheet(view.width, view.height, (canvas) {
      canvas.scale(view.pixelRatio);
      paintSheetBase(
        canvas,
        view.size,
        viewport,
        paperRgb: paperRgb,
        background: background,
      );
      for (final element in _underElements) {
        element.paint(canvas);
      }
      canvas
        ..restore()
        ..restore();
    });
    if (_overElements.isEmpty) return;
    final sheet = view.sheet.intersect(Offset.zero & view.size);
    if (sheet.isEmpty) return;
    final ratio = view.pixelRatio;
    final left = math.max(0, (sheet.left * ratio).floor());
    final top = math.max(0, (sheet.top * ratio).floor());
    final right = math.min(view.width, (sheet.right * ratio).ceil());
    final bottom = math.min(view.height, (sheet.bottom * ratio).ceil());
    if (right <= left || bottom <= top) return;
    _overLeft = left;
    _overTop = top;
    _over = rasterizeSheet(right - left, bottom - top, (canvas) {
      canvas.translate(-left.toDouble(), -top.toDouble());
      canvas.scale(ratio);
      enterSheetUnits(canvas, view.size, viewport);
      for (final element in _overElements) {
        element.paint(canvas);
      }
      canvas
        ..restore()
        ..restore();
    });
  }

  // The image under with [element] drawn over it, exactly as if the whole
  // image had been made with it.
  static ui.Image _addOnto(
    ui.Image under,
    _View view,
    DocumentViewport viewport,
    RenderedElement element,
  ) => rasterizeSheet(view.width, view.height, (canvas) {
    copySheetImage(canvas, under);
    canvas.scale(view.pixelRatio);
    enterSheetUnits(canvas, view.size, viewport);
    element.paint(canvas);
    canvas
      ..restore()
      ..restore();
  });

  // A frame while the view moves: the images of the view they were made
  // for, moved and scaled as the drawing since then; beside them, what
  // they do not hold, from the small image of the whole sheet.
  void _paintMoved(
    Canvas canvas,
    _View now,
    DocumentViewport viewport,
    void Function(Canvas canvas) paintLive,
  ) {
    final then = _view!;
    final factor = now.scale / then.scale;
    Offset place(double x, double y) => Offset(
      now.left + (x - then.left) * factor,
      now.top + (y - then.top) * factor,
    );
    // Where the area of the images now lies.
    final held = Rect.fromPoints(
      place(0, 0),
      place(then.size.width, then.size.height),
    );
    final smooth = Paint()..filterQuality = FilterQuality.medium;
    canvas.save();
    canvas.clipRect(Offset.zero & now.size);
    canvas.save();
    canvas.clipRect(held, clipOp: ui.ClipOp.difference);
    canvas.drawShadow(Path()..addRect(now.sheet), sheetShadow, 5, true);
    if (then.cutsSheet) {
      final whole = _wholeImage(then);
      canvas.translate(now.left, now.top);
      canvas.scale(now.scale / _wholePixelsPerUnit);
      canvas.drawImage(whole, Offset.zero, smooth);
    }
    canvas.restore();
    void moved(ui.Image image, int left, int top) {
      canvas.save();
      canvas.translate(now.left, now.top);
      canvas.scale(factor);
      canvas.translate(-then.left, -then.top);
      canvas.scale(1 / then.pixelRatio);
      canvas.drawImage(image, Offset(left.toDouble(), top.toDouble()), smooth);
      canvas.restore();
    }

    moved(_under!, 0, 0);
    enterSheetUnits(canvas, now.size, viewport);
    paintLive(canvas);
    canvas
      ..restore()
      ..restore();
    final over = _over;
    if (over != null) moved(over, _overLeft, _overTop);
    canvas.restore();
  }

  // The whole sheet with every element of the images, as large as the
  // area of [view] allows.
  ui.Image _wholeImage(_View view) {
    final existing = _whole;
    if (existing != null) return existing;
    final perUnit = math.min(
      view.width / view.documentWidth,
      view.height / view.documentHeight,
    );
    final width = (view.documentWidth * perUnit).ceil().clamp(1, view.width);
    final height = (view.documentHeight * perUnit).ceil().clamp(1, view.height);
    final paperRgb = _paperRgb!;
    final background = _background;
    final elements = [..._underElements, ..._overElements];
    _wholePixelsPerUnit = perUnit;
    return _whole = rasterizeSheet(width, height, (canvas) {
      canvas.scale(perUnit);
      final sheet = Rect.fromLTWH(
        0,
        0,
        view.documentWidth,
        view.documentHeight,
      );
      canvas.clipRect(sheet);
      canvas.drawRect(sheet, Paint()..color = Color(0xff000000 | paperRgb));
      if (background != null) {
        canvas.drawImageRect(
          background,
          Rect.fromLTWH(
            0,
            0,
            background.width.toDouble(),
            background.height.toDouble(),
          ),
          sheet,
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
      for (final element in elements) {
        element.paint(canvas);
      }
    });
  }
}

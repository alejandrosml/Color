// SPDX-License-Identifier: MIT
// What a drawing is made of, as Dart sees it: its elements, its layers, its
// limits, and the refusals of a file. Plain values, copied out of the core.
part of 'rust_document.dart';

/// Bound of layered v4 and v5; v1/v2/v3 retain their smaller native bounds.
const int maxProjectBytes = 95_228_985;
const int maxBackgroundBytes = 68 * 1024 * 1024;
const int maxBackgroundDimension = 8192;
const int maxBackgroundPixels = 16 * 1024 * 1024;

/// Native limits of text objects: UTF-8 bytes, lines and size in document units.
const int maxTextBytes = 2048;
const int maxTextLines = 32;
const double minTextSize = 4;
const double maxTextSize = 2048;
const int maxLayers = 16;

/// The fonts a text may have (EpNewObject.param of a text).
const int textFontCount = 5;

/// Points kept exact by [RustDocument.addObject] (EpNewObject.quant 255);
/// 0 to 10 round them to 1/2^quant of a unit.
const int exactPoints = 255;

/// Colour of the sheet of a new document.
const int whitePaper = 0xffffff;

/// Newest project format that this version of Color reads and writes:
/// version 5 brought locked layers and closed contours, those of the
/// colouring pages; version 6, of Color 1.1, compressed blocks each with its
/// check, and what objects gained (turn, mirror, tools, pressures, gradients,
/// fonts, holes); version 7, of Color 1.3, the passes of the eraser, written
/// only for a drawing that has some, so that one never erased stays
/// readable by Color 1.1 and 1.2; version 8, of Color 1.5, the patterns of the
/// paint pot, written only for a drawing that has one.
const int newestProjectVersion = 8;

/// The format version announced by the first bytes of a Color project, or
/// null when they are not the beginning of one. Only a hint to explain a
/// refusal: the core alone decides what is a valid project.
int? announcedProjectVersion(List<int> bytes) {
  const magic = [0x45, 0x44, 0x55, 0x50, 0x41, 0x49, 0x4e, 0x54]; // EDUPAINT
  if (bytes.length < 12) return null;
  for (var index = 0; index < magic.length; index++) {
    if (bytes[index] != magic[index]) return null;
  }
  // The two bytes after the version are flags that every version leaves at 0.
  if (bytes[10] != 0 || bytes[11] != 0) return null;
  return bytes[8] | bytes[9] << 8;
}

/// A project that the core refused and that announces a newer format: most
/// likely written by a later version of Color. Nothing was loaded from it.
class NewerProjectException extends FormatException {
  NewerProjectException(this.version)
    : super(
        'Ce projet Color annonce le format $version ; cette version de Color '
        'lit les formats 1 à $newestProjectVersion.',
      );
  final int version;
}

// What to throw when the core refuses project bytes.
FormatException _projectRefusal(List<int> bytes) {
  final version = announcedProjectVersion(bytes);
  return version != null && version > newestProjectVersion
      ? NewerProjectException(version)
      : const FormatException(
          'Ce fichier n’est pas un projet Color valide ou sa version est inconnue.',
        );
}

/// The index of each value is the native object kind.
enum VectorKind {
  stroke,
  line,
  rectangle,
  ellipse,
  text,
  stamp,

  /// A closed polygon of three points or more, the last joined to the
  /// first: the zones and the lines of a colouring page. No tool draws one;
  /// a page or a project of version 5 brings them.
  contour;

  /// Text and stamps are boxes without an outline width.
  bool get isBoxObject => this == text || this == stamp;

  /// Rectangles, ovals and contours may have an inside, of its own colour.
  bool get canFill => this == rectangle || this == ellipse || this == contour;
}

/// One layer of the stack, bottom first. [id] is stable within a document.
class LayerData {
  const LayerData({
    required this.id,
    required this.visible,
    required this.objectCount,
    this.locked = false,
  });
  final int id;
  final bool visible;
  final int objectCount;

  /// A layer of a colouring page. The core keeps it whole: it is never the
  /// active layer, never removed nor moved, and its objects never change,
  /// except the colour of a fill that one already has (the paint pot's). It
  /// may be hidden and shown.
  final bool locked;

  @override
  bool operator ==(Object other) =>
      other is LayerData &&
      other.id == id &&
      other.visible == visible &&
      other.objectCount == objectCount &&
      other.locked == locked;
  @override
  int get hashCode => Object.hash(id, visible, objectCount, locked);
}

/// Immutable metadata; reading this does not copy the embedded PNG.
class BackgroundInfo {
  const BackgroundInfo({
    required this.width,
    required this.height,
    required this.byteCount,
  });
  final int width;
  final int height;
  final int byteCount;
}

class DocumentPoint {
  const DocumentPoint(this.x, this.y);
  final double x;
  final double y;
}

/// A pass of the eraser over an element (Color 1.3): the points within
/// [radius] of its line — of its point, for a press without a move — are no
/// longer painted. Where the sheet shows the element before its turn and
/// mirror, as its own points, in units of the sheet.
class ObjectHole {
  const ObjectHole(this.radius, this.order, this.coordinates);

  final double radius;

  /// The number of elements the drawing had when the eraser passed: the
  /// film shows the hole once it has revealed that many.
  final int order;

  /// x then y of each point of its line.
  final Float32List coordinates;

  int get pointCount => coordinates.length >> 1;

  /// Whether [position], where the sheet shows the element before its
  /// turn, is taken away by this pass.
  bool covers(double x, double y) {
    final c = coordinates;
    if (c.length == 2) {
      final dx = x - c[0], dy = y - c[1];
      return dx * dx + dy * dy <= radius * radius;
    }
    for (var i = 2; i < c.length; i += 2) {
      final ax = c[i - 2], ay = c[i - 1];
      final dx = c[i] - ax, dy = c[i + 1] - ay;
      final length = dx * dx + dy * dy;
      var t = length == 0 ? 0.0 : ((x - ax) * dx + (y - ay) * dy) / length;
      t = t.clamp(0.0, 1.0);
      final ex = x - (ax + t * dx), ey = y - (ay + t * dy);
      if (ex * ex + ey * ey <= radius * radius) return true;
    }
    return false;
  }
}

class StrokeData {
  StrokeData(
    List<DocumentPoint> points,
    this.rgb,
    this.width, {
    this.kind = VectorKind.stroke,
    this.fillRgb,
    this.layer = 0,
    this.text,
    this.stamp,
    this.look = ObjectLook.plain,
    this.pressures,
    this.rings,
    this.font = 0,
    ObjectMarks? marks,
    this.holes = const [],
  }) : points = DocumentPoints.of(points),
       marks = marks ?? ObjectMarks.empty;
  final DocumentPoints points;

  /// The passes of the eraser over the element (Color 1.3), oldest first:
  /// where it is no longer painted. Empty for an element never erased.
  final List<ObjectHole> holes;

  /// Turn, mirror, tool and gradient (Color 1.1).
  final ObjectLook look;

  /// The pressure of each point of a freehand stroke drawn with a stylus,
  /// 1 to 255 (the width there is width × p / 255); null otherwise.
  final Uint8List? pressures;

  /// The point count of each ring of a contour with holes (the zone of the
  /// paint pot), filled by the even-odd rule; null for a single ring.
  final Uint32List? rings;

  /// The font of a text: 0 DejaVu Sans, 1 Atkinson Hyperlegible, 2 Comic
  /// Neue, 3 Fredoka, 4 Playwrite France Traditionnelle.
  final int font;

  /// What the screen paints for a stroke of a tool of Color 1.1, or of a
  /// stylus: empty for a stroke painted as a line, as in 1.0.
  final ObjectMarks marks;

  /// x then y of each point, in single precision: what loops over every
  /// point read. See [DocumentPoints].
  Float32List get coordinates => points.coordinates;
  final int rgb;

  /// Outline width; the size of a text; always 1 for a stamp.
  final double width;
  final VectorKind kind;

  /// Colour of the inside of a rectangle, an oval or a contour; null for an
  /// element without one.
  final int? fillRgb;

  /// Identifier of the owning layer.
  final int layer;

  /// Characters of a text object, lines separated by a line feed.
  final String? text;

  /// Catalogue identifier of a stamp object.
  final int? stamp;

  /// Half of the painted outline around the control points.
  double get outlineRadius => kind.isBoxObject ? 0 : width / 2;

  /// Whether it has an inside of another colour than white: a zone of a
  /// colouring page, white when the page is made, once the paint pot has
  /// coloured it.
  bool get colouredInside => fillRgb != null && fillRgb != whitePaper;
}

/// Everything a new object is, for [RustDocument.addObjects].
class NewObject {
  NewObject(
    this.kind,
    this.points, {
    required this.rgb,
    required this.width,
    this.fillRgb,
    this.look = ObjectLook.plain,
    this.pressures,
    this.rings,
    this.param = 0,
    this.text,
    this.quant = exactPoints,
    this.bottom = false,
    this.above,
  });
  final VectorKind kind;
  final List<DocumentPoint> points;
  final int rgb;
  final double width;
  final int? fillRgb;
  final ObjectLook look;
  final Uint8List? pressures;
  final List<int>? rings;
  final int param;
  final String? text;
  final int quant;

  /// At the bottom of the active layer, under what it holds; else on top.
  final bool bottom;

  /// Just above this object of the active layer, whatever [bottom] says: an
  /// object added alone, as the paint pot pours a zone over an earlier one.
  final int? above;

  bool get valid =>
      points.isNotEmpty &&
      points.length <= 100000 &&
      rgb >= 0 &&
      rgb <= 0xffffff &&
      width.isFinite &&
      points.every((p) => p.x.isFinite && p.y.isFinite) &&
      (fillRgb == null || (fillRgb! >= 0 && fillRgb! <= 0xffffff)) &&
      (pressures == null || pressures!.length == points.length) &&
      (text == null ||
          (text!.isNotEmpty && utf8.encode(text!).length <= maxTextBytes)) &&
      (quant == exactPoints || (quant >= 0 && quant <= 10)) &&
      (above == null || above! >= 0);

  // Fills [target], borrowing from [arena] what lives as long as the call.
  void _write(_EpNewObject target, Arena arena) {
    final buffer = arena<_EpPoint>(points.length);
    for (var i = 0; i < points.length; i++) {
      buffer[i].x = points[i].x;
      buffer[i].y = points[i].y;
    }
    target.points = buffer;
    target.count = points.length;
    target.style.kind = kind.index;
    target.style.fillEnabled = fillRgb == null ? 0 : 1;
    target.style.fillRgb = fillRgb ?? 0;
    target.rgb = rgb;
    target.width = width;
    // A stamp of one's own goes with its drawing (own_stamps.dart).
    final drawing = kind == VectorKind.stamp ? ownStampDrawing(param) : null;
    target.param = drawing == null ? param : ownStampParam;
    final carried = drawing ?? text;
    final encoded = carried == null ? null : utf8.encode(carried);
    if (encoded != null) {
      final bytes = arena<Uint8>(encoded.length);
      bytes.asTypedList(encoded.length).setAll(0, encoded);
      target.text = bytes;
      target.textLength = encoded.length;
    } else {
      target.text = nullptr;
      target.textLength = 0;
    }
    _writeLook(target.look, look);
    final pressed = pressures;
    if (pressed != null) {
      final bytes = arena<Uint8>(pressed.length);
      bytes.asTypedList(pressed.length).setAll(0, pressed);
      target.pressures = bytes;
    } else {
      target.pressures = nullptr;
    }
    final kept = rings;
    if (kept != null && kept.isNotEmpty) {
      final counts = arena<Uint32>(kept.length);
      counts.asTypedList(kept.length).setAll(0, kept);
      target.rings = counts;
      target.ringCount = kept.length;
    } else {
      target.rings = nullptr;
      target.ringCount = 0;
    }
    target.quant = quant;
    final over = above;
    target.placement = over != null ? 2 : (bottom ? 1 : 0);
    target.above = over ?? 0;
  }
}

/// The most corners of a magnet shape.
const int maxShapeCorners = 12;

/// The shapes of Color 1.1 drawn in a box; the index is the core's number.
enum NewShape { triangle, star, heart, diamond, hexagon, arrow }

/// What a stroke of the magnet tool became: a line (its ends), a broken line
/// (kind stroke, its corners), a rectangle or an ellipse (its box's corners,
/// an ellipse turned by [rotation]), or a polygon (contour, its corners).
class RecognisedShape {
  const RecognisedShape(this.kind, this.points, this.rotation);
  final VectorKind kind;
  final List<DocumentPoint> points;
  final double rotation;
}

/// A picture that holds too much to become a colouring page.
class PictureTooBusy implements Exception {
  const PictureTooBusy();
}

/// What a damaged project gave: its [document], the layers that were lost
/// (bit i for the layer at position i of its table, emptied) and whether its
/// image was lost.
class DamagedProjectRescue {
  const DamagedProjectRescue(
    this.document, {
    required this.lostLayers,
    required this.lostImage,
  });
  final RustDocument document;
  final int lostLayers;
  final bool lostImage;

  /// Whether the drawing had an image, lost or not.
  bool get hadImage => lostImage || document.backgroundInfo != null;

  /// How many layers were emptied.
  int get lostLayerCount {
    var count = 0;
    for (var bits = lostLayers; bits != 0; bits >>= 1) {
      count += bits & 1;
    }
    return count;
  }
}

/// What the paint pot fills: nothing (the point is on ink), the sheet's own
/// colour (no line closes anything), or the rings of a zone, in pixels of
/// the mask: the outer one and those of its holes, filled even-odd.
class FillZone {
  const FillZone.onInk() : points = null, rings = null, wholeSheet = false;
  const FillZone.wholeSheet() : points = null, rings = null, wholeSheet = true;
  const FillZone.rings(DocumentPoints this.points, Uint32List this.rings)
    : wholeSheet = false;
  final DocumentPoints? points;
  final Uint32List? rings;
  final bool wholeSheet;
  bool get onInk => points == null && !wholeSheet;
}

/// The passes of the eraser over the object at [index] (Color 1.3), or an
/// empty list; checked as the core promises them.
List<ObjectHole> _readHoles(
  _Bindings bindings,
  Pointer<_EpDocument> handle,
  int index,
  Pointer<Size> pointCount,
) {
  final count = bindings.objectHoleCount(handle, index, pointCount);
  if (count == 0) return const [];
  final points = pointCount.value;
  if (count > 4096 || points < count || points > 1000000) {
    throw StateError('Trous de gomme incompatibles avec le contrat C.');
  }
  final holes = calloc<_EpHole>(count);
  final flat = calloc<_EpPoint>(points);
  try {
    if (bindings.copyHoles(handle, index, holes, count, flat, points) !=
        count) {
      throw StateError('Copie des trous de gomme incomplète.');
    }
    final all = flat.cast<Float>().asTypedList(points * 2);
    final read = <ObjectHole>[];
    var next = 0;
    for (var i = 0; i < count; i++) {
      final hole = holes[i];
      final length = hole.pointCount;
      if (length < 1 ||
          next + length > points ||
          !(hole.radius > 0) ||
          !hole.radius.isFinite) {
        throw StateError('Trou de gomme incompatible avec le contrat C.');
      }
      read.add(
        ObjectHole(
          hole.radius,
          hole.order,
          Float32List.fromList(all.sublist(next * 2, (next + length) * 2)),
        ),
      );
      next += length;
    }
    if (next != points) {
      throw StateError('Trous de gomme incompatibles avec le contrat C.');
    }
    return List.unmodifiable(read);
  } finally {
    calloc.free(flat);
    calloc.free(holes);
  }
}

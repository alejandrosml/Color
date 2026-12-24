// SPDX-License-Identifier: MIT
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'baked_pictures.dart';
import 'tool_pictures.dart';
import 'vector_art.dart';

enum EduArt {
  brush,
  newPage,
  folder,
  save,
  exportImage,
  undo,
  redo,
  mascot,
  line,
  rectangle,
  ellipse,
  select,
  text,
  stamp,
  layers,
  fill,
  eraser,
  gallery,
  printer,
  options,
  film,
  magic,
  shapes,
  magnet,
  universes,
  // The small pictures of the pebbles (Color 1.2).
  help,
  about,
  zoomIn,
  zoomOut,
  wholeSheet,
  moveSheet,
  bigSheet,
  onPicture,
  turn,
  mirror,
  // The last ones the interface drew itself (step G3): the drawer of a
  // rail, the pipette and the palette of the older children.
  allTools,
  pipette,
  palette,
  // « Une idée ? », « Mon coloriage » and « Mes tampons » (Color 1.5).
  idea,
  toPage,
  toStamp;

  /// The SVG file of the core that draws it, `art/interface/<key>.svg` (Color
  /// 1.1: every picture of the interface is a file; see vector_art.dart).
  String get svgKey => switch (this) {
    brush => 'pinceau',
    newPage => 'nouveau',
    folder => 'ouvrir',
    save => 'enregistrer',
    exportImage => 'exporter',
    undo => 'annuler',
    redo => 'retablir',
    mascot => 'mascotte',
    line => 'ligne',
    rectangle => 'rectangle',
    ellipse => 'ovale',
    select => 'choisir',
    text => 'texte',
    stamp => 'tampon',
    layers => 'calques',
    fill => 'remplir',
    eraser => 'gomme',
    gallery => 'galerie',
    printer => 'imprimer',
    options => 'options',
    film => 'film',
    magic => 'magie',
    shapes => 'formes',
    magnet => 'aimant',
    universes => 'univers',
    help => 'aide',
    about => 'a-propos',
    zoomIn => 'zoom-plus',
    zoomOut => 'zoom-moins',
    wholeSheet => 'toute-la-feuille',
    moveSheet => 'deplacer',
    bigSheet => 'en-grand',
    onPicture => 'sur-une-image',
    turn => 'tourner',
    mirror => 'retourner',
    allTools => 'tous-les-outils',
    pipette => 'pipette',
    palette => 'palette',
    idea => 'idee',
    toPage => 'coloriage',
    toStamp => 'mon-tampon',
  };
}

/// Original, resolution-independent artwork for a labelled control or helper.
/// The parent supplies its action name and accessibility semantics.
class EduIllustration extends StatelessWidget {
  const EduIllustration({super.key, required this.art, this.size = 32})
    : assert(size > 0 && size < double.infinity);

  final EduArt art;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _EduArtPainter(art, pixelRatioOf(context))),
      ),
    ),
  );
}

/// The two little circles of the clicks of a shape made of two: where the
/// shape starts and where it ends. Since Color 1.3 they take the colours of
/// the tool's picture: the greens of the ruler for the line, the yellow and
/// the deep orange of the corners of the rectangle and the oval. The sheet
/// marks the clicks with the same colours and the same ink.
class ShapeMarkColours {
  const ShapeMarkColours._(this.start, this.end);
  final Color start;
  final Color end;

  static const ink = _EduArtPainter.ink;
  static const line = ShapeMarkColours._(
    _EduArtPainter.rulerGreen,
    _EduArtPainter.rulerInk,
  );
  static const rectangle = ShapeMarkColours._(
    _EduArtPainter.shapeYellow,
    _EduArtPainter.shapeDeep,
  );
  static const oval = rectangle;
}

class _EduArtPainter extends CustomPainter {
  _EduArtPainter(this.art, [this.pixelRatio = 1])
    : super(repaint: BakedPictures.arrivals);
  final EduArt art;

  /// The pixels of the screen per logical pixel: the picture of the core is
  /// laid from an image made at that density (Color 1.4, baked_pictures.dart).
  final double pixelRatio;

  static const ink = Color(0xff293d4b);
  static const teal = Color(0xff43ac9c);
  static const mint = Color(0xffb7e6d2);
  static const purple = Color(0xff9a82c9);
  static const sunshine = Color(0xffffcd62);
  static const coral = Color(0xffed8c88);
  static const paper = Color(0xfffffcf0);
  // The hues of the marks of the shapes of Color 1.3, as in the pictures of
  // their tools (core/tools/make_tool_art.py); the pictures themselves are
  // in tool_pictures.dart.
  static const rulerGreen = Color(0xff2fbf8a);
  static const rulerInk = Color(0xff0c6b45);
  static const shapeYellow = Color(0xffffc145);
  static const shapeDeep = Color(0xffd9541a);

  Paint _fill(Color color) => Paint()..color = color;
  Paint _stroke([Color color = ink, double width = 2.5]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _shape(Canvas canvas, Path path, Color color) {
    canvas.drawPath(path, _fill(color));
    canvas.drawPath(path, _stroke());
  }

  void _rounded(
    Canvas canvas,
    Rect rect,
    double radius,
    Color color, {
    bool outline = true,
  }) {
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(shape, _fill(color));
    if (outline) canvas.drawRRect(shape, _stroke());
  }

  void _oval(Canvas canvas, Rect rect, Color color, {bool outline = true}) {
    canvas.drawOval(rect, _fill(color));
    if (outline) canvas.drawOval(rect, _stroke());
  }

  // A picture made as an SVG file from the start, on the same grid of 64
  // units: without the catalogue of the core — a library older than this
  // interface — a plain shape stands for it: a control is never an empty
  // place.
  void _picture(Canvas canvas, String key) {
    switch (key) {
      case 'film':
        _rounded(canvas, const Rect.fromLTWH(8, 14, 48, 36), 6, paper);
        _shape(
          canvas,
          Path()
            ..moveTo(26, 23)
            ..lineTo(42, 32)
            ..lineTo(26, 41)
            ..close(),
          teal,
        );
      case 'magie':
        // A star.
        final star = Path();
        for (var i = 0; i < 10; i++) {
          final radius = i.isEven ? 24.0 : 10.0;
          final angle = -math.pi / 2 + math.pi * i / 5;
          final x = 32 + radius * math.cos(angle);
          final y = 34 + radius * math.sin(angle);
          i == 0 ? star.moveTo(x, y) : star.lineTo(x, y);
        }
        _shape(canvas, star..close(), sunshine);
      case 'formes':
        _shape(
          canvas,
          Path()
            ..moveTo(32, 10)
            ..lineTo(56, 52)
            ..lineTo(8, 52)
            ..close(),
          teal,
        );
      case 'aimant':
        _shape(
          canvas,
          Path()
            ..moveTo(12, 54)
            ..lineTo(12, 30)
            ..arcToPoint(
              const Offset(52, 30),
              radius: const Radius.circular(20),
            )
            ..lineTo(52, 54)
            ..lineTo(40, 54)
            ..lineTo(40, 30)
            ..arcToPoint(
              const Offset(24, 30),
              radius: const Radius.circular(8),
              clockwise: false,
            )
            ..lineTo(24, 54)
            ..close(),
          coral,
        );
      case 'univers':
        // Three rounds of colour.
        _oval(canvas, const Rect.fromLTWH(8, 10, 28, 28), sunshine);
        _oval(canvas, const Rect.fromLTWH(30, 13, 26, 26), coral);
        _oval(canvas, const Rect.fromLTWH(18, 29, 28, 28), mint);
      default:
        // A wheel: a disc with its hub.
        _oval(canvas, const Rect.fromLTWH(10, 10, 44, 44), purple);
        _oval(canvas, const Rect.fromLTWH(24, 24, 16, 16), paper);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    // The SVG file of the picture, as the core describes it. The drawings
    // below are those of before, which the files repeat shape for shape, and
    // for the tools those of Color 1.3, written from their files
    // (tool_pictures.dart): they stand in for them only with a core that has
    // no catalogue.
    final picture = VectorArtCatalog.instance?[art.svgKey];
    if (picture != null) {
      canvas.restore();
      BakedPictures.paint(canvas, picture, Offset.zero & size, pixelRatio, (
        canvas,
        size,
      ) {
        canvas.scale(size.width / 64, size.height / 64);
        picture.paint(canvas, const Rect.fromLTWH(0, 0, 64, 64));
      });
      return;
    }
    switch (art) {
      case EduArt.brush:
        paintBrushPicture(canvas);
      case EduArt.newPage:
        _page(canvas);
      case EduArt.folder:
        _folder(canvas);
      case EduArt.save:
        _folder(canvas, saved: true);
      case EduArt.exportImage:
        _export(canvas);
      case EduArt.undo:
        _history(canvas);
      case EduArt.redo:
        canvas.translate(64, 0);
        canvas.scale(-1, 1);
        _history(canvas);
      case EduArt.mascot:
        // The companion of the window is the study « Debout pour peindre »
        // of the logo, chosen by the owner on 8 October 2026; without the
        // core, the drawing of before.
        _mascot(canvas);
      case EduArt.line:
        paintLinePicture(canvas);
      case EduArt.rectangle:
        paintRectanglePicture(canvas);
      case EduArt.ellipse:
        paintEllipsePicture(canvas);
      case EduArt.text:
        paintTextPicture(canvas);
      case EduArt.stamp:
        paintStampPicture(canvas);
      case EduArt.layers:
        _layers(canvas);
      case EduArt.fill:
        paintFillPicture(canvas);
      case EduArt.eraser:
        paintEraserPicture(canvas);
      case EduArt.gallery:
        _gallery(canvas);
      case EduArt.printer:
        _printer(canvas);
      case EduArt.options:
        _picture(canvas, 'options');
      case EduArt.film:
        _picture(canvas, 'film');
      case EduArt.magic:
        _picture(canvas, 'magie');
      case EduArt.shapes:
        _picture(canvas, 'formes');
      case EduArt.magnet:
        _picture(canvas, 'aimant');
      case EduArt.universes:
        _picture(canvas, 'univers');
      case EduArt.help ||
          EduArt.about ||
          EduArt.zoomIn ||
          EduArt.zoomOut ||
          EduArt.wholeSheet ||
          EduArt.moveSheet ||
          EduArt.bigSheet ||
          EduArt.onPicture ||
          EduArt.turn ||
          EduArt.mirror ||
          EduArt.allTools ||
          EduArt.pipette ||
          EduArt.palette ||
          EduArt.idea ||
          EduArt.toPage ||
          EduArt.toStamp:
        _picture(canvas, art.svgKey);
      case EduArt.select:
        paintSelectPicture(canvas);
    }
    canvas.restore();
  }

  // Three sheets laid on top of each other, the top one in front.
  void _layers(Canvas canvas) {
    Path sheet(double top) => Path()
      ..moveTo(32, top)
      ..lineTo(57, top + 12)
      ..lineTo(32, top + 24)
      ..lineTo(7, top + 12)
      ..close();
    _shape(canvas, sheet(31), teal);
    _shape(canvas, sheet(19), sunshine);
    _shape(canvas, sheet(7), coral);
  }

  // Two drawings kept one behind the other: the album of saved pictures.
  void _gallery(Canvas canvas) {
    canvas.save();
    canvas.translate(30, 30);
    canvas.rotate(-math.pi / 14);
    _rounded(canvas, const Rect.fromLTRB(-22, -20, 20, 14), 4, mint);
    canvas.restore();
    _rounded(canvas, const Rect.fromLTRB(14, 20, 58, 56), 4, paper);
    _oval(canvas, const Rect.fromLTRB(40, 25, 52, 37), sunshine);
    final hill = Path()
      ..moveTo(17, 53)
      ..lineTo(29, 37)
      ..lineTo(38, 46)
      ..lineTo(44, 41)
      ..lineTo(55, 53)
      ..close();
    canvas.drawPath(hill, _fill(teal));
    canvas.drawPath(hill, _stroke(ink, 2));
  }

  // A printer: the blank sheet goes in at the top, the drawing comes out.
  void _printer(Canvas canvas) {
    _rounded(canvas, const Rect.fromLTRB(19, 7, 45, 26), 2, paper);
    _rounded(canvas, const Rect.fromLTRB(7, 22, 57, 46), 6, mint);
    _oval(canvas, const Rect.fromLTRB(44, 27, 51, 34), coral);
    _rounded(canvas, const Rect.fromLTRB(16, 37, 48, 58), 2, paper);
    canvas.drawLine(
      const Offset(22, 45),
      const Offset(42, 45),
      _stroke(teal, 3),
    );
    canvas.drawLine(
      const Offset(22, 51),
      const Offset(35, 51),
      _stroke(purple, 3),
    );
  }

  void _page(Canvas canvas) {
    _shape(
      canvas,
      Path()
        ..moveTo(17, 7)
        ..lineTo(39, 7)
        ..lineTo(51, 19)
        ..lineTo(51, 52)
        ..quadraticBezierTo(51, 57, 46, 57)
        ..lineTo(17, 57)
        ..quadraticBezierTo(12, 57, 12, 52)
        ..lineTo(12, 12)
        ..quadraticBezierTo(12, 7, 17, 7)
        ..close(),
      paper,
    );
    _shape(
      canvas,
      Path()
        ..moveTo(39, 7)
        ..lineTo(39, 19)
        ..lineTo(51, 19)
        ..close(),
      mint,
    );
    final star = Path();
    for (var point = 0; point < 10; point++) {
      final angle = -math.pi / 2 + point * math.pi / 5;
      final radius = point.isEven ? 12.0 : 5.9;
      final x = 31 + math.cos(angle) * radius;
      final y = 36 + math.sin(angle) * radius;
      if (point == 0) {
        star.moveTo(x, y);
      } else {
        star.lineTo(x, y);
      }
    }
    _shape(canvas, star..close(), sunshine);
  }

  void _folder(Canvas canvas, {bool saved = false}) {
    _shape(
      canvas,
      Path()
        ..moveTo(8, 18)
        ..quadraticBezierTo(8, 13, 13, 13)
        ..lineTo(25, 13)
        ..lineTo(31, 20)
        ..lineTo(51, 20)
        ..quadraticBezierTo(56, 20, 56, 25)
        ..lineTo(54, 48)
        ..lineTo(8, 48)
        ..close(),
      sunshine,
    );
    _shape(
      canvas,
      Path()
        ..moveTo(8, 29)
        ..lineTo(56, 29)
        ..lineTo(52, 50)
        ..quadraticBezierTo(51, 54, 47, 54)
        ..lineTo(16, 54)
        ..quadraticBezierTo(12, 54, 11, 50)
        ..close(),
      saved ? teal : mint,
    );
    if (saved) {
      _oval(canvas, const Rect.fromLTRB(33, 34, 60, 61), paper);
      canvas.drawPath(
        Path()
          ..moveTo(40, 47)
          ..lineTo(45, 52)
          ..lineTo(54, 42),
        _stroke(teal, 4),
      );
    } else {
      canvas.drawLine(
        const Offset(21, 41),
        const Offset(42, 41),
        _stroke(teal, 4),
      );
    }
  }

  void _export(Canvas canvas) {
    _rounded(canvas, const Rect.fromLTRB(8, 15, 49, 56), 6, paper);
    _oval(
      canvas,
      const Rect.fromLTRB(16, 22, 26, 32),
      sunshine,
      outline: false,
    );
    _shape(
      canvas,
      Path()
        ..moveTo(14, 48)
        ..lineTo(25, 35)
        ..lineTo(33, 43)
        ..lineTo(40, 36)
        ..lineTo(44, 48)
        ..close(),
      mint,
    );
    // Arrow leaving the picture: an export, not an upload to a cloud service.
    canvas.drawPath(
      Path()
        ..moveTo(37, 26)
        ..lineTo(56, 7)
        ..moveTo(42, 7)
        ..lineTo(56, 7)
        ..lineTo(56, 21),
      _stroke(purple, 6),
    );
  }

  void _history(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(46, 51)
        ..cubicTo(63, 30, 38, 17, 15, 26),
      _stroke(purple, 8),
    );
    _shape(
      canvas,
      Path()
        ..moveTo(9, 26)
        ..lineTo(24, 13)
        ..lineTo(24, 36)
        ..close(),
      teal,
    );
  }

  void _mascot(Canvas canvas) {
    // Color 1.3: the card of the portrait, standing up in its golden frame,
    // the companion's face inside — a shape no tool has.
    const skin = Color(0xfff4cdb4);
    const hair = Color(0xff6c4843);
    const gold = Color(0xffe0ac2b);
    const sky = Color(0xffbfe6ff);
    const shirt = Color(0xff43ac9c);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(9.5, 1.5, 45, 61),
        const Radius.circular(12),
      ),
      _fill(ink),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(11.2, 3.2, 41.6, 57.6),
        const Radius.circular(10.4),
      ),
      _fill(gold),
    );
    final window = RRect.fromRectAndRadius(
      const Rect.fromLTWH(13.6, 5.6, 36.8, 52.8),
      const Radius.circular(8.4),
    );
    canvas.save();
    canvas.clipRRect(window);
    canvas.drawRRect(window, _fill(sky));
    canvas.drawOval(const Rect.fromLTRB(14, 44, 50, 76), _fill(shirt));
    canvas.drawRect(const Rect.fromLTRB(28, 36, 36, 46), _fill(skin));
    canvas.drawOval(const Rect.fromLTRB(18, 14, 46, 42), _fill(skin));
    canvas.drawPath(
      Path()
        ..moveTo(17.6, 27)
        ..cubicTo(16, 13, 26, 9.6, 32, 10.6)
        ..cubicTo(40, 9, 47, 15, 46.4, 27)
        ..cubicTo(42, 21, 36, 19.4, 31, 20)
        ..cubicTo(25, 20.2, 20.6, 22, 17.6, 27)
        ..close(),
      _fill(hair),
    );
    canvas.drawCircle(const Offset(27.4, 29), 1.8, _fill(ink));
    canvas.drawCircle(const Offset(36.6, 29), 1.8, _fill(ink));
    canvas.drawPath(
      Path()
        ..moveTo(27.4, 33.6)
        ..quadraticBezierTo(32, 38, 36.6, 33.6),
      _stroke(ink, 1.8),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EduArtPainter oldDelegate) =>
      oldDelegate.art != art || oldDelegate.pixelRatio != pixelRatio;
}

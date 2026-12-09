// SPDX-License-Identifier: MIT
// The eraser of Color 1.3 against a pixel oracle: real Rust documents, real
// passes of the eraser, painted by the renderer that the sheet, the exports,
// the print and the paint pot share. Every pixel whose centre the eraser went
// over is paper; every pixel of the element away from it keeps its paint;
// only the pixels on an edge, which smoothing shades, are not judged.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:edupaint_flutter_study/document_renderer.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:flutter_test/flutter_test.dart';

const _side = 160;

/// The element alone, on a transparent image of [_side] pixels a side, one
/// unit of the sheet a pixel.
Future<Uint8List> _painted(StrokeData data, {int? holesUpTo}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final element = RenderedElement(data);
  if (holesUpTo == null) {
    element.paint(canvas);
  } else {
    element.paint(canvas, holesUpTo: holesUpTo);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(_side, _side);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

double _distanceToPath(double x, double y, List<DocumentPoint> path) {
  if (path.length == 1) {
    return math.sqrt(
      (x - path[0].x) * (x - path[0].x) + (y - path[0].y) * (y - path[0].y),
    );
  }
  var best = double.infinity;
  for (var i = 1; i < path.length; i++) {
    final a = path[i - 1], b = path[i];
    final dx = b.x - a.x, dy = b.y - a.y;
    final length = dx * dx + dy * dy;
    var t = length == 0 ? 0.0 : ((x - a.x) * dx + (y - a.y) * dy) / length;
    t = t.clamp(0.0, 1.0);
    final ex = x - (a.x + t * dx), ey = y - (a.y + t * dy);
    best = math.min(best, math.sqrt(ex * ex + ey * ey));
  }
  return best;
}

/// Where a filled rectangle of [low]–[high], turned by [look] about its
/// centre, paints, as the oracle knows it: the signed distance to its edge,
/// positive inside.
double _insideRectangle(
  double x,
  double y,
  DocumentPoint low,
  DocumentPoint high,
  ObjectLook look,
) {
  final cx = (low.x + high.x) / 2, cy = (low.y + high.y) / 2;
  final dx = x - cx, dy = y - cy;
  final cos = math.cos(look.rotation), sin = math.sin(look.rotation);
  var u = dx * cos + dy * sin;
  var v = -dx * sin + dy * cos;
  if (look.mirrorX) u = -u;
  if (look.mirrorY) v = -v;
  final hx = (high.x - low.x) / 2, hy = (high.y - low.y) / 2;
  return math.min(hx - u.abs(), hy - v.abs());
}

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  test(
    'what the eraser went over is paper, the rest keeps its paint',
    () async {
      final random = math.Random(1303);
      var judged = 0;
      for (var round = 0; round < 12; round++) {
        final document = RustDocument(width: _side, height: _side);
        try {
          final low = DocumentPoint(
            30 + random.nextDouble() * 20,
            30 + random.nextDouble() * 20,
          );
          final high = DocumentPoint(
            low.x + 50 + random.nextDouble() * 40,
            low.y + 40 + random.nextDouble() * 40,
          );
          final look = ObjectLook(
            rotation: (random.nextDouble() * 2 - 1) * math.pi * .9,
            mirrorX: random.nextBool(),
            mirrorY: random.nextBool(),
          );
          document.addObject(
            VectorKind.rectangle,
            [low, high],
            rgb: 0x203040,
            width: 1,
            fillRgb: 0xd03020,
            look: look,
          );
          // A rub of a few calls, as the studio makes them, and a press.
          final radius = 4 + random.nextDouble() * 10;
          final walk = <DocumentPoint>[
            DocumentPoint(
              random.nextDouble() * _side,
              random.nextDouble() * _side,
            ),
          ];
          for (var step = 0; step < 6; step++) {
            final last = walk.last;
            walk.add(
              DocumentPoint(
                last.x + (random.nextDouble() * 2 - 1) * 60,
                last.y + (random.nextDouble() * 2 - 1) * 60,
              ),
            );
          }
          var merge = false;
          for (var i = 1; i < walk.length; i++) {
            final changed = document.rub(
              [walk[i - 1], walk[i]],
              radius,
              targets: const [0],
              merge: merge,
            );
            merge = merge || changed > 0;
          }
          final press = DocumentPoint(
            (low.x + high.x) / 2,
            (low.y + high.y) / 2,
          );
          document.rub([press], radius, targets: const [0]);
          final data = document.strokes.single;
          final pixels = await _painted(data);
          for (var y = 0; y < _side; y++) {
            for (var x = 0; x < _side; x++) {
              final px = x + .5, py = y + .5;
              final inside = _insideRectangle(px, py, low, high, look);
              final erased = math.min(
                _distanceToPath(px, py, walk) - radius,
                _distanceToPath(px, py, [press]) - radius,
              );
              final alpha = pixels[(y * _side + x) * 4 + 3];
              // Edges are shaded by smoothing: a pixel and a half away from
              // any of them, the answer is exact.
              if (inside.abs() < 1.5 || erased.abs() < 1.5) continue;
              judged++;
              if (inside < 0 || erased < 0) {
                expect(alpha, 0, reason: 'round $round: ($x, $y) shows paint');
              } else {
                expect(
                  alpha,
                  255,
                  reason: 'round $round: ($x, $y) lost its paint',
                );
              }
            }
          }
          // The film shows no pass made after what it has drawn so far.
          final before = await _painted(data, holesUpTo: 0);
          for (var y = 0; y < _side; y++) {
            for (var x = 0; x < _side; x++) {
              final inside = _insideRectangle(x + .5, y + .5, low, high, look);
              if (inside > 1.5) {
                expect(before[(y * _side + x) * 4 + 3], 255);
              }
            }
          }
        } finally {
          document.dispose();
        }
      }
      // The oracle judged most of the pixels: the test means something.
      expect(judged, greaterThan(12 * _side * _side ~/ 2));
    },
    skip: !available,
  );

  test('the holes come back from a saved drawing as they were', () {
    final document = RustDocument();
    try {
      document.addStroke(
        const [DocumentPoint(100, 100), DocumentPoint(300, 120)],
        rgb: 0x112233,
        width: 12,
      );
      document.rub(
        const [DocumentPoint(200, 60), DocumentPoint(210, 160)],
        8,
        targets: const [0],
      );
      document.endRub();
      final bytes = document.exportProject();
      // Version 7: a drawing with passes of the eraser.
      expect(announcedProjectVersion(bytes), 7);
      final back = RustDocument.fromProject(bytes);
      try {
        final [hole] = back.strokes.single.holes;
        final [original] = document.strokes.single.holes;
        expect(hole.radius, original.radius);
        expect(hole.order, original.order);
        expect(hole.coordinates, original.coordinates);
      } finally {
        back.dispose();
      }
      // Color 1.2 read version 6 at most: it says the drawing is newer.
      expect(announcedProjectVersion(bytes)! > 6, isTrue);
    } finally {
      document.dispose();
    }
  }, skip: !available);
}

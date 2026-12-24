// SPDX-License-Identifier: MIT
// What the eraser leaves out when it paints its small rectangle again (Color
// 1.5): an element that says it does not paint in a square must not have a
// single pixel there, whatever its tool, its width, its turn.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:edupaint_flutter_study/document_renderer.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:flutter_test/flutter_test.dart';

const _side = 400;
const _square = 20;

Future<Uint8List> _painted(RenderedElement element) async {
  final recorder = ui.PictureRecorder();
  element.paint(ui.Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(_side, _side);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

bool _hasPaint(Uint8List pixels, int left, int top) {
  for (var y = top; y < top + _square; y++) {
    for (var x = left; x < left + _square; x++) {
      if (pixels[4 * (y * _side + x) + 3] != 0) return true;
    }
  }
  return false;
}

void main() {
  testWidgets('no tool paints where it says it does not', (tester) async {
    await tester.runAsync(() async {
      var leftOut = 0;
      for (final tool in BrushTool.values) {
        for (final width in const [3.0, 12.0, 34.0]) {
          final document = RustDocument(width: _side, height: _side);
          try {
            // A trait that goes round the sheet: its box holds everything.
            document.addObject(
              VectorKind.stroke,
              [
                for (var i = 0; i <= 40; i++)
                  DocumentPoint(
                    200 + 130 * math.cos(i * math.pi / 22),
                    200 + 110 * math.sin(i * math.pi / 22),
                  ),
              ],
              width: width,
              rgb: 0x2f6fd0,
              look: ObjectLook.plain.copyWith(tool: tool),
            );
            final element = RenderedElement(document.strokes.single);
            final pixels = await _painted(element);
            for (var top = 0; top < _side; top += _square) {
              for (var left = 0; left < _side; left += _square) {
                final says = element.mayPaintIn(
                  ui.Rect.fromLTWH(
                    left.toDouble(),
                    top.toDouble(),
                    _square.toDouble(),
                    _square.toDouble(),
                  ),
                );
                if (says) continue;
                leftOut++;
                expect(
                  _hasPaint(pixels, left, top),
                  isFalse,
                  reason: '$tool, $width wide, at $left, $top',
                );
              }
            }
          } finally {
            document.dispose();
          }
        }
      }
      // And it does leave out the middle of the ring, not only its outside.
      expect(leftOut, greaterThan(3000));
    });
  });
}

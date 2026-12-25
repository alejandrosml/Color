// SPDX-License-Identifier: MIT
// The patterns of the paint pot (Color 1.5): the tiles are those of the core,
// they are painted inside the shape only, and the pot pours them.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:edupaint_flutter_study/document_renderer.dart';
import 'package:edupaint_flutter_study/pot_motifs.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/tool_variants.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/studio_driver.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  final patterns = [
    for (final kind in PourKind.values)
      if (kind.kind.motif != null) kind,
  ];

  test('every pattern is a tile of the core', () {
    expect(patterns, hasLength(motifOutlines.length));
    final document = RustDocument(width: 400, height: 300);
    for (final pour in patterns) {
      document.addObject(
        VectorKind.rectangle,
        const [DocumentPoint(40, 60), DocumentPoint(240, 200)],
        rgb: 0x293d4b,
        width: 3,
        fillRgb: pour.fillOf(0x3370d1),
        look: pour.lookOf(ObjectLook.plain, 0x3370d1, 0xe83d48),
      );
    }
    final svg = document.exportSvg();
    for (final (index, outline) in motifOutlines.indexed) {
      expect(patterns[index].kind.motif, index);
      expect(svg, contains('d="$outline" fill="#3370d1"'));
    }
    expect(svg, contains('x="40" y="60" width="40" height="40"'));
    // Kept by the project, whose version says that it is newer.
    final bytes = document.exportProject();
    expect(bytes[8], newestProjectVersion);
    final again = RustDocument.fromProject(bytes);
    expect(
      [for (final s in again.strokes) s.look],
      [for (final s in document.strokes) s.look],
    );
    again.dispose();
    document.dispose();
  }, skip: !available);

  test('the ground of a pattern is paler than its colour, never as white', () {
    for (final rgb in [0xe83d48, 0xeebf4e, 0x1a1a1a, 0xf4b7cf, 0x4db266]) {
      final ground = ui.Color(0xff000000 | motifGround(rgb));
      expect(
        ground.computeLuminance(),
        greaterThan(ui.Color(0xff000000 | rgb).computeLuminance()),
      );
      expect(ground.computeLuminance(), lessThan(.95));
    }
    expect(motifGround(0xffffff), 0xb9cbdc);
  });

  testWidgets('a pattern stays inside its shape and starts at its corner', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final element = RenderedElement(
        StrokeData(
          const [DocumentPoint(20, 20), DocumentPoint(180, 180)],
          0xffffff,
          .1,
          kind: VectorKind.ellipse,
          fillRgb: 0xffffff,
          look: PourKind.squares.lookOf(ObjectLook.plain, 0x0000ff, 0),
        ),
      );
      final recorder = ui.PictureRecorder();
      element.paint(ui.Canvas(recorder));
      final image = await recorder.endRecording().toImage(200, 200);
      final data = (await image.toByteData())!;
      int at(int x, int y) => data.getUint32((y * 200 + x) * 4);
      // Two squares side by side, near the middle; outside, nothing.
      expect(at(90, 90), 0x0000ffff);
      expect(at(110, 90), 0xffffffff);
      expect(at(110, 110), 0x0000ffff);
      expect(at(24, 24), 0);
      expect(at(176, 176), 0);
      image.dispose();
    });
  });

  testWidgets('the pot pours a pattern, and one colour takes it away', (
    tester,
  ) async {
    final studio = StudioDriver(tester);
    await studio.start();
    await studio.tap('tool-ellipse');
    await studio.drag(const Offset(-120, -90), const Offset(120, 90));
    await studio.tap('tool-fill');
    await studio.tap('color-e83d48');
    await studio.tap('pour-stars');
    await studio.pour();
    var document = await studio.saved();
    try {
      final shape = document.strokes.single;
      expect(shape.look.gradient, GradientKind.stars);
      expect(shape.look.gradientRgb, 0xe83d48);
      expect(shape.fillRgb, motifGround(0xe83d48));
    } finally {
      document.dispose();
    }
    // The paper around, in waves: a zone of the whole sheet, under all.
    await studio.tap('pour-waves');
    await studio.pour(const Offset(-250, -150));
    studio.expectCount(2);
    await studio.tap('pour-plain');
    await studio.pour();
    document = await studio.saved();
    try {
      final [sheet, shape] = document.strokes;
      expect(sheet.look.gradient, GradientKind.waves);
      expect(shape.look, ObjectLook.plain);
      expect(shape.fillRgb, 0xe83d48);
    } finally {
      document.dispose();
    }
    expect(tester.takeException(), isNull);
    await studio.finish();
  }, skip: !available);
}

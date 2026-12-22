// SPDX-License-Identifier: MIT
// « Mon coloriage » (Color 1.5): a drawing made into a colouring page, then
// coloured with the paint pot.
import 'dart:io';

import 'package:edupaint_flutter_study/drawing_to_page.dart';
import 'package:edupaint_flutter_study/png_export.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/tool_variants.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/studio_driver.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  final shots = Platform.environment['COLOR_SHOTS'];

  Future<void> shot(RustDocument document, String name) async {
    if (shots == null) return;
    final png = await exportDocumentPng(
      document.visibleStrokes,
      width: document.width,
      height: document.height,
      paperRgb: document.paperRgb,
    );
    File('$shots/$name.png').writeAsBytesSync(png);
  }

  test('the picture of a sheet has two pixels a unit, less when large', () {
    expect(pagePictureSize(1200, 800), (1897, 1265));
    expect(pagePictureSize(400, 300), (800, 600));
    expect(pagePictureSize(16384, 100), (4096, 25));
    expect(pagePictureSize(16384, 16384), (1549, 1549));
  });

  testWidgets('what the child sees becomes the lines of a page', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final document = RustDocument(width: 1200, height: 800);
      expect(await colouringPageOf(document), isNull);
      void stroke(List<(double, double)> points, int rgb, double width) =>
          document.addObject(
            VectorKind.stroke,
            [for (final (x, y) in points) DocumentPoint(x, y)],
            rgb: rgb,
            width: width,
          );
      // Grass, a sun, a house and its roof, a window, a person of lines,
      // and stamps.
      document.addObject(
        VectorKind.rectangle,
        const [DocumentPoint(4, 620), DocumentPoint(1196, 796)],
        rgb: 0x3a8f4a,
        width: 2,
        fillRgb: 0x7ecb6f,
      );
      document.addObject(
        VectorKind.ellipse,
        const [DocumentPoint(960, 50), DocumentPoint(1110, 200)],
        rgb: 0xf0a020,
        width: 6,
        fillRgb: 0xffd23f,
      );
      document.addObject(
        VectorKind.rectangle,
        const [DocumentPoint(180, 360), DocumentPoint(480, 640)],
        rgb: 0x29323a,
        width: 6,
        fillRgb: 0xf6c9a0,
      );
      document.addObject(
        VectorKind.contour,
        const [
          DocumentPoint(140, 360),
          DocumentPoint(330, 200),
          DocumentPoint(520, 360),
        ],
        rgb: 0x29323a,
        width: 6,
        fillRgb: 0xf6d2cf,
        // Paint, not lines: the page has the roof alone.
        look: PourKind.stars.lookOf(ObjectLook.plain, 0xd9483b, 0),
      );
      stroke(
        [(240, 430), (320, 430), (320, 510), (240, 510), (240, 430)],
        0x2f6fd0,
        7,
      );
      stroke([(380, 640), (380, 520), (440, 520), (440, 640)], 0x6b3f1d, 26);
      stroke([(640, 640), (680, 560), (720, 640)], 0x101010, 8);
      stroke([(680, 560), (680, 460)], 0x101010, 8);
      stroke([(630, 500), (680, 480), (740, 500)], 0x101010, 8);
      document.addObject(
        VectorKind.ellipse,
        const [DocumentPoint(645, 390), DocumentPoint(715, 460)],
        rgb: 0x101010,
        width: 8,
      );
      stroke(
        [(560, 90), (640, 60), (720, 90), (800, 60), (880, 100)],
        0x58a6e8,
        34,
      );
      for (final (index, stamp) in [8, 19, 3].indexed) {
        document.addStamp(
          DocumentPoint(800 + 130.0 * index, 520),
          DocumentPoint(920 + 130.0 * index, 640),
          stamp: stamp,
          rgb: 0xd9483b,
        );
      }
      // The eraser takes a bite of the sun.
      document.rub(const [DocumentPoint(1100, 190)], 34, targets: const [1]);
      await shot(document, 'page-0-dessin');
      final watch = Stopwatch()..start();
      final page = await colouringPageOf(document);
      if (shots != null) {
        // ignore: avoid_print
        print('${watch.elapsedMilliseconds} ms');
      }
      expect(page, isNotNull);
      await shot(page!, 'page-1-coloriage');
      expect((page.width, page.height), (1200, 800));
      expect(page.undoCount, 0);
      expect(page.lockedLayers, hasLength(1));
      expect(page.hasPageZones, isFalse);
      expect(page.madePaintOrder, isEmpty);
      expect(page.unlockedPaintOrder, isEmpty);
      // The drawing is untouched.
      expect(document.lockedLayers, isEmpty);
      page.dispose();
      document.dispose();
    });
  }, skip: !available);

  testWidgets('the page is coloured with the pot, its lines stay', (
    tester,
  ) async {
    final studio = StudioDriver(tester);
    await studio.start();
    // Nothing drawn: a word, and the sheet stays.
    Future<void> toPage(Finder until) async {
      await studio.tap('drawingToPage');
      for (var i = 0; i < 300; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (until.evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
    }

    final word = find.textContaining('Dessine d’abord');
    await toPage(word);
    expect(word, findsOneWidget);

    await studio.tap('tool-ellipse');
    await studio.drag(const Offset(-120, -90), const Offset(120, 90));
    studio.expectCount(1);
    final leave = find.byKey(const Key('discardChanges'));
    await toPage(leave);
    await tester.tap(leave);
    for (var i = 0; i < 100 && !studio.caption.contains(': 0'); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pumpAndSettle();
    }
    // The page is not what the child made: nothing is counted yet.
    studio.expectCount(0);
    await studio.tap('tool-fill');
    await studio.tap('color-eebf4e');
    await studio.pour();
    studio.expectCount(1);
    // On a line of the page the pot changes nothing.
    final line = studio.sheetCenter;
    await tester.tapAt(line + const Offset(120, 0));
    await tester.pumpAndSettle();
    final document = await studio.saved();
    try {
      final zones = document.strokes.where((s) => s.look.zone).toList();
      expect(zones, hasLength(1));
      expect(zones.single.fillRgb, 0xeebf4e);
      for (final (index, stroke) in document.strokes.indexed) {
        if (document.isLockedObject(index)) expect(stroke.fillRgb, 0x2f3d4a);
      }
      expect(document.hasPageZones, isFalse);
      expect(document.lockedLayers, {2});
      if (shots != null) {
        await tester.runAsync(() => shot(document, 'page-2-peinte'));
      }
    } finally {
      document.dispose();
    }
    await studio.tap('undo');
    studio.expectCount(0);
    expect(tester.takeException(), isNull);
    await studio.finish();
  }, skip: !available);
}

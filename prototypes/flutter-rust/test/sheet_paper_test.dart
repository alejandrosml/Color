// SPDX-License-Identifier: MIT
// The papers that « Nouveau » offers (Color 1.5): lines printed under the
// drawing, which no tool changes, and sheets of another colour.
import 'dart:io';

import 'package:edupaint_flutter_study/new_sheet_dialog.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/sheet_paper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/studio_driver.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  test('every paper is a sheet of the core', () {
    for (final paper in SheetPaper.values) {
      for (final shape in NewSheetShape.values) {
        final document = RustDocument.onPaper(
          width: shape.width,
          height: shape.height,
          paperRgb: paper.rgb,
          pattern: paper.pattern,
        );
        expect(document.paperRgb, paper.rgb);
        expect(document.canUndo, isFalse);
        expect(document.madeCount, 0);
        expect(document.unlockedPaintOrder, isEmpty);
        expect(document.hasPageZones, isFalse);
        expect(document.strokes.isEmpty, paper.pattern == 0);
        for (final index in document.paintOrder) {
          expect(document.isPaperPattern(index), isTrue);
        }
        document.dispose();
      }
    }
  }, skip: !available);

  Future<void> newOn(StudioDriver studio, String paper) async {
    await studio.tap('newProject');
    final button = find.byKey(Key('paper-$paper'));
    await studio.tester.ensureVisible(button);
    await studio.tester.pumpAndSettle();
    await studio.tester.tap(button);
    await studio.tester.pumpAndSettle();
    await studio.tap('createNewSheet');
  }

  testWidgets('the pot, the eraser and « Annuler » leave the lines alone', (
    tester,
  ) async {
    final studio = StudioDriver(tester);
    await studio.start();
    await newOn(studio, 'squares');
    studio.expectCount(0);
    await studio.tap('tool-ellipse');
    await studio.drag(const Offset(-120, -90), const Offset(120, 90));
    await studio.tap('tool-fill');
    await studio.tap('color-eebf4e');
    // Between two lines of the paper: the whole ellipse, not a square of it.
    await studio.pour(const Offset(30, 10));
    studio.expectCount(1);
    var document = await studio.saved();
    try {
      final drawn = [
        for (final (index, stroke) in document.strokes.indexed)
          if (!document.isPaperPattern(index)) stroke,
      ];
      expect(drawn.single.fillRgb, 0xeebf4e);
    } finally {
      document.dispose();
    }
    // On the paper around: the sheet takes the colour, under its lines.
    await studio.pour(const Offset(-250, -150));
    await studio.tap('tool-eraser');
    await studio.drag(const Offset(-260, -160), const Offset(260, 160));
    document = await studio.saved();
    try {
      expect(document.paperRgb, 0xeebf4e);
      final lines = [
        for (final (index, stroke) in document.strokes.indexed)
          if (document.isPaperPattern(index)) stroke,
      ];
      expect(lines, hasLength(2));
      for (final line in lines) {
        expect(line.holes, isEmpty);
        expect(line.fillRgb, 0xc3d9ea);
      }
    } finally {
      document.dispose();
    }
    for (var i = 0; i < 3; i++) {
      await studio.tap('undo');
    }
    expect(studio.caption, contains('élément'));
    expect(tester.takeException(), isNull);
    await studio.finish();
  }, skip: !available);

  testWidgets('a black sheet puts in hand a colour that shows on it', (
    tester,
  ) async {
    final studio = StudioDriver(tester);
    await studio.start();
    await studio.tap('color-1a1a1a');
    await newOn(studio, 'black');
    await studio.drag(const Offset(-80, 0), const Offset(80, 20));
    final document = await studio.saved();
    try {
      expect(document.paperRgb, 0x23262b);
      expect(document.strokes.single.rgb, 0xffffff);
    } finally {
      document.dispose();
    }
    await studio.finish();
  }, skip: !available);
}

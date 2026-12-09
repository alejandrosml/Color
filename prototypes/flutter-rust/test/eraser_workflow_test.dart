// SPDX-License-Identifier: MIT
// Real Rust documents; only dialogs' destinations and storage are in memory.
// The eraser of Color 1.3 erases where it passes, whatever is painted there:
// each element it touches keeps a hole, on every layer in its reach.
import 'dart:io';

import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/size_choice.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_test/flutter_test.dart';

import 'support/studio_driver.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  // Three medium stamps in a row: boxes of 150 units centred on y = 400.
  Future<void> threeStamps(StudioDriver studio) async {
    await studio.tap('tool-stamp');
    for (final x in [300.0, 600.0, 900.0]) {
      await studio.click(studio.at(x, 400));
    }
    studio.expectCount(3);
  }

  // How many holes each element of the saved drawing has.
  Future<List<int>> holeCounts(StudioDriver studio) async {
    final document = await studio.saved();
    try {
      return [for (final object in document.strokes) object.holes.length];
    } finally {
      document.dispose();
    }
  }

  testWidgets(
    'a press of the eraser leaves a dot in what it touches, one step each',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      await threeStamps(studio);
      await studio.tap('saveProject');
      expect(studio.isDirty, isFalse);

      await studio.tap('tool-eraser');
      // The eraser has three sizes; nothing to choose among.
      expect(onPressedOf(tester, 'galetSize'), isNotNull);
      expect(onPressedOf(tester, 'galetWhich'), isNull);
      expect(isChosen(tester, 'tool-eraser'), isTrue);
      // The bare sheet has nothing to erase.
      await studio.click(studio.at(100, 100));
      studio.expectCount(3);
      expect(studio.isDirty, isFalse);

      await studio.click(studio.at(600, 400));
      // The stamp stays, with a hole where the eraser pressed.
      studio.expectCount(3);
      expect(studio.isDirty, isTrue);
      await studio.click(studio.at(300, 400));
      studio.expectCount(3);
      // Annuler takes the holes back one by one, the last first.
      await studio.tap('undo');
      expect(studio.isDirty, isTrue);
      await studio.tap('undo');
      // Back on the saved drawing: nothing left to save.
      expect(studio.isDirty, isFalse);
      await studio.tap('redo');
      await studio.tap('redo');
      final document = await studio.saved();
      try {
        final [first, second, third] = document.strokes;
        expect(third.holes, isEmpty);
        for (final (object, x) in [(first, 300.0), (second, 600.0)]) {
          final [dot] = object.holes;
          expect(dot.pointCount, 1);
          expect(dot.coordinates[0], closeTo(x, 1));
          expect(dot.coordinates[1], closeTo(400, 1));
        }
      } finally {
        document.dispose();
      }
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets(
    'a glide erases where it passes, across several elements in one step, and nothing beyond the sheet',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      await threeStamps(studio);
      // A fourth stamp in the corner, pushed back whole onto the sheet.
      await studio.click(studio.at(10, 400));
      studio.expectCount(4);
      await studio.tap('tool-eraser');

      // Across the stamps at 600 and 900, then out through the left edge
      // at the height of the corner stamp, beside the sheet.
      final gesture = await tester.startGesture(
        studio.sheetCenter + studio.at(600, 250),
      );
      await gesture.moveTo(studio.sheetCenter + studio.at(600, 400));
      await tester.pump();
      await gesture.moveTo(studio.sheetCenter + studio.at(900, 400));
      await tester.pump();
      await gesture.moveTo(studio.sheetCenter + studio.at(900, 100));
      await gesture.moveTo(studio.sheetCenter + studio.at(-60, 100));
      await gesture.moveTo(studio.sheetCenter + studio.at(-60, 400));
      await gesture.up();
      await tester.pumpAndSettle();
      studio.expectCount(4);
      expect(await holeCounts(studio), [0, 1, 1, 0]);
      // One gesture: one step brings every stamp back whole.
      await studio.tap('undo');
      expect(await holeCounts(studio), [0, 0, 0, 0]);
      await studio.tap('redo');
      expect(await holeCounts(studio), [0, 1, 1, 0]);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets(
    'a quick glide does not jump over a thin line: it erases it there',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      await studio.tap('tool-line');
      await studio.drag(studio.at(450, 300), studio.at(450, 500));
      await studio.drag(studio.at(750, 300), studio.at(750, 500));
      studio.expectCount(2);
      await studio.tap('tool-eraser');
      // Two samples only, far on either side of the first line.
      final gesture = await tester.startGesture(
        studio.sheetCenter + studio.at(300, 400),
      );
      await gesture.moveTo(studio.sheetCenter + studio.at(600, 400));
      await gesture.up();
      await tester.pumpAndSettle();
      // The first line stays one line, with a hole where the eraser passed.
      studio.expectCount(2);
      final document = await studio.saved();
      try {
        final [first, other] = document.strokes;
        expect(first.kind, VectorKind.line);
        expect(first.points, hasLength(2));
        final [hole] = first.holes;
        expect(hole.coordinates[1], closeTo(400, 1));
        expect(hole.coordinates.last, closeTo(400, 1));
        expect(other.holes, isEmpty);
      } finally {
        document.dispose();
      }
      await studio.tap('undo');
      expect(await holeCounts(studio), [0, 0]);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets(
    'rubbing to and fro along a thick trait bites it, one trait, in one step to undo',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      await studio.tap('tool-stroke');
      await studio.tap('width-4');
      final trait = await tester.startGesture(
        studio.sheetCenter + studio.at(200, 400),
      );
      for (var x = 220.0; x <= 1000; x += 20) {
        await trait.moveTo(studio.sheetCenter + studio.at(x, 400));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await trait.up();
      await tester.pumpAndSettle();
      studio.expectCount(1);
      await studio.tap('saveProject');
      expect(studio.isDirty, isFalse);
      final width = (await studio.saved()).let((document) {
        try {
          return document.strokes.single.width;
        } finally {
          document.dispose();
        }
      });

      await studio.tap('tool-eraser');
      await studio.tap('size-small');
      // Along the upper edge of the trait, to and fro: a bite.
      final edge = 400 - width / 2 + 2;
      final rub = await tester.startGesture(
        studio.sheetCenter + studio.at(400, edge),
      );
      for (final x in [500.0, 600.0, 700.0, 600.0, 500.0]) {
        await rub.moveTo(studio.sheetCenter + studio.at(x, edge));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await rub.up();
      await tester.pumpAndSettle();
      // Still one trait: nothing was cut through.
      studio.expectCount(1);
      expect(studio.isDirty, isTrue);
      // One Annuler gives the whole trait back, as it was saved.
      await studio.tap('undo');
      expect(studio.isDirty, isFalse);
      await studio.tap('redo');
      final document = await studio.saved();
      try {
        final object = document.strokes.single;
        expect(object.kind, VectorKind.stroke);
        // One pass, that grew with every move of the gesture.
        final [hole] = object.holes;
        expect(hole.pointCount, 6);
        expect(hole.radius, lessThan(width / 2));
      } finally {
        document.dispose();
      }
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets('Échap ends an eraser gesture and nothing more is erased', (
    tester,
  ) async {
    final studio = StudioDriver(tester);
    await studio.start();
    await threeStamps(studio);
    await studio.tap('tool-eraser');
    final gesture = await tester.startGesture(
      studio.sheetCenter + studio.at(450, 250),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await gesture.moveTo(studio.sheetCenter + studio.at(600, 400));
    await gesture.moveTo(studio.sheetCenter + studio.at(900, 400));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(await holeCounts(studio), [0, 0, 0]);
    // The tool is still the eraser: a new press erases again.
    await studio.click(studio.at(900, 400));
    expect(await holeCounts(studio), [0, 0, 1]);
    await studio.finish();
  }, skip: !available);

  testWidgets(
    'the eraser erases on every layer it reaches and leaves hidden layers alone',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      await studio.tap('tool-stamp');
      await studio.tap('size-large');
      await studio.click(studio.at(600, 400));
      await studio.layers(() => studio.tap('addLayer'));
      await studio.tap('size-small');
      await studio.click(studio.at(600, 400));
      studio.expectCount(2);

      await studio.tap('tool-eraser');
      await studio.click(studio.at(600, 400));
      // Both stamps, one over the other, keep the same hole.
      studio.expectCount(2);
      expect(await holeCounts(studio), [1, 1]);
      await studio.tap('undo');
      await studio.layers(() => studio.tap('layer-visible-1'));
      // The upper layer is hidden: the eraser reaches the large stamp only.
      await studio.tap('tool-eraser');
      await studio.click(studio.at(600, 400));
      final document = await studio.saved();
      try {
        final [large, small] = document.strokes;
        expect(large.layer, 0);
        expect(large.holes, hasLength(1));
        expect(small.holes, isEmpty);
        expect(document.layers.map((layer) => layer.visible), [true, false]);
      } finally {
        document.dispose();
      }
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets(
    'what a gesture erases all over leaves the drawing when it ends, in its step',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      // A dot of the brush, and a long trait.
      await studio.tap('tool-stroke');
      await studio.click(studio.at(300, 300));
      await studio.drag(studio.at(100, 600), studio.at(1000, 600));
      studio.expectCount(2);
      await studio.tap('tool-eraser');
      await studio.tap('size-large');
      // The large eraser covers the dot whole; it crosses the trait.
      final gesture = await tester.startGesture(
        studio.sheetCenter + studio.at(300, 300),
      );
      await tester.pump();
      // While the gesture goes on, the dot is there, erased.
      studio.expectCount(2);
      await gesture.moveTo(studio.sheetCenter + studio.at(500, 700));
      await gesture.up();
      await tester.pumpAndSettle();
      studio.expectCount(1);
      expect(await holeCounts(studio), [1]);
      // One step: Annuler brings the dot back, and the trait whole.
      await studio.tap('undo');
      studio.expectCount(2);
      expect(await holeCounts(studio), [0, 0]);
      await studio.tap('redo');
      studio.expectCount(1);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets('the three sizes of the eraser make holes of three widths', (
    tester,
  ) async {
    final studio = StudioDriver(tester);
    await studio.start();
    await threeStamps(studio);
    await studio.tap('tool-eraser');
    for (final (size, x) in [
      (ObjectSize.small, 300.0),
      (ObjectSize.medium, 600.0),
      (ObjectSize.large, 900.0),
    ]) {
      await studio.tap('size-${size.name}');
      await studio.click(studio.at(x, 400));
    }
    final document = await studio.saved();
    try {
      final radii = [
        for (final object in document.strokes) object.holes.single.radius,
      ];
      // As wide on the screen as their sizes say, whatever the zoom.
      final pixels = [for (final size in ObjectSize.values) eraserPixels(size)];
      expect(radii[1] / radii[0], closeTo(pixels[1] / pixels[0], 1e-3));
      expect(radii[2] / radii[1], closeTo(pixels[2] / pixels[1], 1e-3));
    } finally {
      document.dispose();
    }
    await studio.finish();
  }, skip: !available);

  testWidgets(
    'erased traits, shapes and texts all come back with Annuler, and a click in a hole reaches what shows through',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      await studio.tap('tool-stroke');
      await studio.drag(studio.at(100, 100), studio.at(300, 150));
      await studio.tap('tool-line');
      await studio.drag(studio.at(100, 300), studio.at(300, 300));
      await studio.tap('tool-ellipse');
      await studio.drag(studio.at(500, 100), studio.at(700, 250));
      await studio.addText('mot', x: 800, y: 500);
      studio.expectCount(4);
      final before = await studio.svg();

      await studio.tap('tool-eraser');
      // A hollow oval keeps its empty middle: nothing to erase there.
      await studio.click(studio.at(600, 175));
      expect(await holeCounts(studio), [0, 0, 0, 0]);
      await studio.click(studio.at(600, 100));
      await studio.click(studio.at(200, 300));
      await studio.click(studio.at(200, 125));
      await studio.click(studio.at(820, 520));
      studio.expectCount(4);
      expect(await holeCounts(studio), [1, 1, 1, 1]);

      // Choisir: a click in the hole of the text does not take it; one on
      // what is left of it does.
      await studio.tap('tool-select');
      await studio.click(studio.at(820, 520));
      expect(find.byKey(const Key('growSelection')), findsNothing);
      await studio.click(studio.at(870, 540));
      expect(find.byKey(const Key('growSelection')), findsOneWidget);

      await studio.tap('tool-eraser');
      for (var step = 0; step < 4; step++) {
        await studio.tap('undo');
      }
      expect(await studio.svg(), before);
      final document = await studio.saved();
      try {
        expect(document.strokes.map((object) => object.kind), [
          VectorKind.stroke,
          VectorKind.line,
          VectorKind.ellipse,
          VectorKind.text,
        ]);
        expect(
          document.strokes.map((object) => object.holes.length),
          everyElement(0),
        );
      } finally {
        document.dispose();
      }
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );
}

extension<T> on T {
  R let<R>(R Function(T value) apply) => apply(this);
}

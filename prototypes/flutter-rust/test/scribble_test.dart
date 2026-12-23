// SPDX-License-Identifier: MIT
// « Gribouille » (Color 1.5): every finger draws, a mouse draws without a
// press, a tap or a key makes a picture appear, and only a long press on the
// padlock leaves. With the real core: what was drawn is in the document.
import 'dart:io';

import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/scribble.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/studio_driver.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  Finder key(String name) => find.byKey(Key(name));

  test('the sheet has the shape of the window', () {
    expect(scribbleSheet(const Size(1440, 900)), (1200, 750));
    expect(scribbleSheet(const Size(900, 1440)), (750, 1200));
    // A very long window, or none: a sheet all the same.
    expect(scribbleSheet(const Size(4000, 100)), (1200, 480));
    expect(scribbleSheet(Size.zero), (1200, 800));
  });

  Future<StudioDriver> begin(WidgetTester tester) async {
    final store = StudioOptionsStore.memory(const StudioOptions());
    addTearDown(store.dispose);
    final studio = StudioDriver(tester, options: store);
    await studio.start(size: const Size(1280, 800));
    await studio.openOptions();
    await tester.ensureVisible(key('startScribble'));
    await tester.pumpAndSettle();
    await tester.tap(key('startScribble'));
    await tester.pumpAndSettle();
    expect(key('scribbleSheet'), findsOneWidget);
    return studio;
  }

  Future<void> leave(WidgetTester tester) async {
    final adult = await tester.startGesture(
      tester.getCenter(key('scribbleLock')),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await adult.up();
    await tester.pumpAndSettle();
    expect(key('scribbleSheet'), findsNothing);
  }

  testWidgets('three fingers draw three traits of three colours at once', (
    tester,
  ) async {
    final studio = await begin(tester);
    final fingers = <TestGesture>[];
    for (var i = 0; i < 3; i++) {
      fingers.add(
        await tester.startGesture(
          Offset(300, 200 + i * 150),
          pointer: 10 + i,
          kind: PointerDeviceKind.touch,
        ),
      );
    }
    for (var step = 1; step <= 10; step++) {
      for (var i = 0; i < 3; i++) {
        await fingers[i].moveBy(Offset(40, step.isEven ? 12 : -12));
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.pump();
    await leave(tester);
    studio.expectCount(3);
    expect(studio.isDirty, isTrue);
    final document = await studio.saved();
    try {
      expect(document.width, 1200);
      expect(document.height, 750);
      expect(document.strokes.map((s) => s.kind).toSet(), {VectorKind.stroke});
      expect(document.strokes.map((s) => s.rgb), scribbleColours.take(3));
    } finally {
      document.dispose();
    }
    // An ordinary drawing: Annuler takes the last trait away.
    await studio.tap('undo');
    studio.expectCount(2);
    await studio.finish();
  }, skip: !available);

  testWidgets('a finger that still draws when the adult leaves loses nothing', (
    tester,
  ) async {
    final studio = await begin(tester);
    final child = await tester.startGesture(
      const Offset(300, 300),
      pointer: 900,
      kind: PointerDeviceKind.touch,
    );
    for (var step = 1; step <= 10; step++) {
      await child.moveBy(Offset(30, step.isEven ? 12 : -12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await leave(tester);
    expect(tester.takeException(), isNull);
    // Its trait is on the sheet of the studio, once.
    studio.expectCount(1);
    expect(studio.isDirty, isTrue);
    await child.up();
    await tester.pump();
    studio.expectCount(1);
    await studio.finish();
  }, skip: !available);

  testWidgets('a mouse that moves draws, and one that rests has finished', (
    tester,
  ) async {
    final studio = await begin(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(200, 300));
    addTearDown(mouse.removePointer);
    for (var trait = 0; trait < 2; trait++) {
      for (var step = 0; step < 12; step++) {
        await mouse.moveBy(Offset(25, step.isEven ? 10 : -10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 600));
    }
    // A shiver of the mouse is no trait.
    await mouse.moveBy(const Offset(3, 0));
    await tester.pump(const Duration(milliseconds: 600));
    await leave(tester);
    studio.expectCount(2);
    await studio.finish();
  }, skip: !available);

  testWidgets('a tap and a key make a picture appear, whole on the sheet', (
    tester,
  ) async {
    final studio = await begin(tester);
    await tester.tapAt(const Offset(4, 790));
    await tester.pump();
    // The time between two keys is that of a real clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    // Held down, or pressed at once again: one picture.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    await leave(tester);
    studio.expectCount(2);
    final document = await studio.saved();
    try {
      for (final object in document.strokes) {
        expect(object.kind, VectorKind.stamp);
        for (final point in object.points) {
          expect(point.x, inInclusiveRange(0, document.width));
          expect(point.y, inInclusiveRange(0, document.height));
        }
      }
    } finally {
      document.dispose();
    }
    await studio.finish();
  }, skip: !available);

  testWidgets('a short press on the padlock says what to do, and stays', (
    tester,
  ) async {
    final studio = await begin(tester);
    await tester.pump(const Duration(seconds: 6));
    expect(key('scribbleNote'), findsNothing);
    await tester.tap(key('scribbleLock'));
    await tester.pumpAndSettle();
    expect(key('scribbleNote'), findsOneWidget);
    expect(key('scribbleSheet'), findsOneWidget);
    // Neither the system's « back » nor Échap pressed once leaves.
    await tester.binding.handlePopRoute();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key('scribbleSheet'), findsOneWidget);
    // Nothing was drawn by all this.
    await leave(tester);
    studio.expectCount(0);
    await studio.finish();
  }, skip: !available);

  testWidgets('many traits are painted once for all, and none is lost', (
    tester,
  ) async {
    final studio = await begin(tester);
    for (var i = 0; i < 60; i++) {
      final at = Offset(120 + (i % 12) * 80.0, 120 + (i ~/ 12) * 120.0);
      final finger = await tester.startGesture(at);
      await finger.moveBy(const Offset(30, 8));
      await finger.moveBy(const Offset(20, -10));
      await finger.up();
    }
    await tester.pump();
    expect(tester.takeException(), isNull);
    await leave(tester);
    studio.expectCount(60);
    await studio.finish();
  }, skip: !available);
}

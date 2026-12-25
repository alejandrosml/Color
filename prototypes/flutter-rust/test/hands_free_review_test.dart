// SPDX-License-Identifier: MIT
// Opt-in review pictures of « Pour toutes les mains » (Color 1.5): the ring
// of a pointer at rest, the light of the switches, the rose of the winds.
// Drawn by the application's own widgets with real fonts: a way to LOOK,
// not a qualification.
//
//   COLOR_REVIEW_DIR=/absolute/output flutter test test/hands_free_review_test.dart
//
// Without that variable the test is skipped and writes nothing.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:edupaint_flutter_study/decor_view.dart';
import 'package:edupaint_flutter_study/hands_free.dart';
import 'package:edupaint_flutter_study/main.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'flutter_test_config.dart';
import 'support/memory_files.dart';
import 'support/memory_gallery.dart';
import 'support/review_fonts.dart';

void main() {
  final output = Platform.environment['COLOR_REVIEW_DIR'];
  final available =
      output != null && Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  const boundaryKey = ValueKey('review-boundary');

  Future<void> shot(WidgetTester tester, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundaryKey),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final file = File('$output/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> start(
    WidgetTester tester,
    Size size,
    StudioOptions options,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    debugDecorNow = () => testDecorTime;
    final store = StudioOptionsStore.memory(options);
    addTearDown(store.dispose);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: EduPaintApp(
          files: MemoryFiles(),
          recoveryStorage: MemoryRecovery(),
          gallery: MemoryGallery(),
          options: store,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
  }

  HandsPicture shown(WidgetTester tester) =>
      tester.state<HandsFreeState>(find.byType(HandsFree)).picture.value;

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'review pictures of the ways to lead Color',
    (tester) async {
      await tester.runAsync(loadReviewFonts);
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);

      await start(
        tester,
        const Size(1280, 800),
        const StudioOptions(universe: 'bureau', dwell: DwellTime.medium),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(640, 2));
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('tool-stamp'))));
      for (var time = 0; time < 800; time += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shot(tester, 'arret-sur-un-outil');
      await mouse.moveTo(
        tester.getCenter(find.byKey(const Key('drawingSurface'))),
      );
      for (var time = 0; time < 700; time += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shot(tester, 'arret-sur-la-feuille');
      await mouse.removePointer();

      const switches = StudioOptions(
        universe: 'bureau',
        switches: SwitchMode.two,
      );
      for (final (name, size) in [
        ('large', const Size(1280, 800)),
        ('petite', const Size(700, 540)),
        ('haute', const Size(800, 1100)),
      ]) {
        await start(tester, size, switches);
        await shot(tester, '$name-1-feuille');
        await press(tester, LogicalKeyboardKey.space);
        await shot(tester, '$name-2-groupe');
        await press(tester, LogicalKeyboardKey.enter);
        await press(tester, LogicalKeyboardKey.space);
        await shot(tester, '$name-3-dans-le-groupe');
        while (shown(tester).inGroup) {
          await press(tester, LogicalKeyboardKey.space);
        }
        for (var step = 0; step < 20; step++) {
          if (shown(tester).name == 'La feuille') break;
          await press(tester, LogicalKeyboardKey.space);
        }
        await press(tester, LogicalKeyboardKey.enter);
        await press(tester, LogicalKeyboardKey.enter);
        await press(tester, LogicalKeyboardKey.space);
        await shot(tester, '$name-4-rose');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        for (var frame = 0; frame < 60; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await shot(tester, '$name-5-en-route');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
      }
    },
    skip: !available,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

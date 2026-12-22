// SPDX-License-Identifier: MIT
// The pictures of the interface baked into images (Color 1.4): laid from an
// image made once at the density of the screen, they show the pixels their
// outlines drew; the image is made again for another size or density, and
// let go when memory runs short.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:edupaint_flutter_study/baked_pictures.dart';
import 'package:edupaint_flutter_study/child_art.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  Future<Uint8List> shown(
    WidgetTester tester,
    EduArt art,
    double size,
    double ratio,
  ) async {
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: Colors.white,
              child: EduIllustration(art: art, size: size),
            ),
          ),
        ),
      ),
    );
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: ratio);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        return data!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    });
    return bytes!;
  }

  testWidgets('a picture of the interface is laid from an image made once: '
      'the pixels of its outlines', (tester) async {
    addTearDown(() {
      debugBakePictures = true;
      BakedPictures.clear();
    });
    for (final (art, size, ratio) in [
      (EduArt.brush, 64.0, 2.0),
      (EduArt.mascot, 74.0, 1.5),
      (EduArt.eraser, 30.0, 1.0),
    ]) {
      debugBakePictures = false;
      final outlines = await shown(tester, art, size, ratio);
      debugBakePictures = true;
      BakedPictures.clear();
      final made = debugBakedImages;
      final baked = await shown(tester, art, size, ratio);
      expect(debugBakedImages, made + 1, reason: art.name);
      expect(baked.length, outlines.length);
      // The same, but for a few values at the edges of the groups of the
      // companion, whose layers the engine cuts a little differently in an
      // image: one in a thousand at most, by a few levels.
      var differing = 0;
      var worst = 0;
      for (var index = 0; index < baked.length; index++) {
        final gap = (baked[index] - outlines[index]).abs();
        if (gap > 2) differing++;
        if (gap > worst) worst = gap;
      }
      expect(
        differing,
        lessThanOrEqualTo(baked.length ~/ 500),
        reason: '${art.name} × $ratio: $differing values, up to $worst',
      );
      expect(worst, lessThan(64), reason: '${art.name} × $ratio');
      // Shown again: the same image.
      await shown(tester, art, size, ratio);
      expect(debugBakedImages, made + 1, reason: art.name);
    }
    // Another size, another density: another image.
    final made = debugBakedImages;
    await shown(tester, EduArt.brush, 64, 3);
    expect(debugBakedImages, made + 1);
    await shown(tester, EduArt.brush, 80, 3);
    expect(debugBakedImages, made + 2);
    // Memory short: the images go, and are made again when shown.
    tester.binding.handleMemoryPressure();
    await shown(tester, EduArt.brush, 80, 3);
    expect(debugBakedImages, made + 3);
    // Behind the other windows: the same.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await shown(tester, EduArt.brush, 80, 3);
    expect(debugBakedImages, made + 4);
  }, skip: !available);
}

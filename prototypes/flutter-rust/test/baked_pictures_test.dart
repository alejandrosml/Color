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

  testWidgets('while Color starts the studio comes first, then the images, '
      'two at a time', (tester) async {
    addTearDown(BakedPictures.clear);
    BakedPictures.clear();
    final made = debugBakedImages;
    BakedPictures.letStudioComeFirst();
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Wrap(
          children: [
            EduIllustration(art: EduArt.brush, size: 40),
            EduIllustration(art: EduArt.eraser, size: 40),
            EduIllustration(art: EduArt.line, size: 40),
            EduIllustration(art: EduArt.text, size: 40),
            EduIllustration(art: EduArt.stamp, size: 40),
          ],
        ),
      ),
    );
    // The first image of the studio waits for none of them.
    expect(debugBakedImages, made);
    expect(BakedPictures.waiting.value, isTrue);
    await tester.pump(BakedPictures.patience ~/ 2);
    expect(debugBakedImages, made);
    // Then two for each image of the screen, never more, until all are there.
    var before = made;
    for (var frame = 0; frame < 12 && BakedPictures.waiting.value; frame++) {
      await tester.pump(
        frame == 0 ? BakedPictures.patience : const Duration(milliseconds: 16),
      );
      expect(debugBakedImages - before, lessThanOrEqualTo(2));
      before = debugBakedImages;
    }
    expect(BakedPictures.waiting.value, isFalse);
    expect(debugBakedImages, made + 5);
    // At rest nothing more is painted for them.
    expect(tester.binding.hasScheduledFrame, isFalse);
  }, skip: !available);

  testWidgets('large pictures that come together take their turn, and what '
      'is in their place says so', (tester) async {
    addTearDown(BakedPictures.clear);
    BakedPictures.clear();
    final made = debugBakedImages;
    final drawn = <int>[];
    final stood = <int>[];
    await tester.pumpWidget(
      Column(
        children: [
          for (var index = 0; index < 4; index++)
            CustomPaint(
              size: const Size(50, 20),
              painter: _Turn(index, drawn, stood),
            ),
        ],
      ),
    );
    expect(drawn, isEmpty);
    expect(stood, [0, 1, 2, 3]);
    for (var frame = 1; frame <= 4; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(debugBakedImages, made + frame);
    }
    expect(drawn, [0, 1, 2, 3]);
    await tester.pumpAndSettle();
    expect(debugBakedImages, made + 4);
    expect(drawn, hasLength(4));
  });
}

class _Turn extends CustomPainter {
  _Turn(this.index, this.drawn, this.stood)
    : super(repaint: BakedPictures.arrivals);
  final int index;
  final List<int> drawn;
  final List<int> stood;

  @override
  void paint(Canvas canvas, Size size) => BakedPictures.paint(
    canvas,
    ('turn', index),
    Offset.zero & size,
    1,
    (canvas, size) => drawn.add(index),
    meanwhile: (canvas, bounds) => stood.add(index),
  );

  @override
  bool shouldRepaint(_Turn old) => false;
}

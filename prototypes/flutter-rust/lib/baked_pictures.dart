// SPDX-License-Identifier: MIT
// The pictures of the interface baked into images (Color 1.4).
//
// Impeller, which draws Color on every system since Flutter 3.47, keeps no
// image of what it drew: at every image of the screen — 60 or 120 a second
// while a child draws — it cuts every outline that is shown into triangles
// again: the 1 257 segments of the card « Mon dessin », the 5 341 of the
// companion standing, the outlines of every tool. Baked once into an image
// at the size and the density of the screen, a picture is laid in one pass.
// The image is made again when its size, the density or what it shows
// changes; the oldest go when there are too many, and all of them when
// Color goes behind or the system runs short of memory.
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// For tests: the pictures drawn outline by outline, as before.
@visibleForTesting
bool debugBakePictures = true;

/// How many images of pictures were made, for tests.
@visibleForTesting
int debugBakedImages = 0;

/// The images of the pictures, the most recently used last.
class BakedPictures with WidgetsBindingObserver {
  BakedPictures._();

  static final _instance = BakedPictures._();
  static bool _watching = false;

  /// No image larger than this, in pixels: a picture that large is drawn
  /// with its outlines.
  static const largest = 1024 * 1024;

  /// The pixels of all the images kept, at most.
  static const most = 4 * 1024 * 1024;

  // In the order of their last use: a map keeps its order.
  static final _images = <Object, ui.Image>{};
  static var _pixels = 0;

  /// Paints in [bounds] of [canvas] what [draw] draws in a box of that
  /// size, from an image made at [pixelRatio] pixels per unit of [canvas]
  /// and kept under [key], which must name all that changes the drawing.
  static void paint(
    Canvas canvas,
    Object key,
    Rect bounds,
    double pixelRatio,
    void Function(Canvas canvas, Size size) draw,
  ) {
    if (bounds.isEmpty) return;
    final width = (bounds.width * pixelRatio).ceil();
    final height = (bounds.height * pixelRatio).ceil();
    if (!debugBakePictures ||
        !pixelRatio.isFinite ||
        pixelRatio <= 0 ||
        width * height > largest) {
      canvas.save();
      canvas.translate(bounds.left, bounds.top);
      draw(canvas, bounds.size);
      canvas.restore();
      return;
    }
    if (!_watching) {
      _watching = true;
      WidgetsBinding.instance.addObserver(_instance);
    }
    final full = (key, width, height);
    var image = _images.remove(full);
    if (image == null) {
      final recorder = ui.PictureRecorder();
      final baking = Canvas(recorder);
      baking.scale(pixelRatio);
      draw(baking, bounds.size);
      final picture = recorder.endRecording();
      try {
        image = picture.toImageSync(width, height);
      } finally {
        picture.dispose();
      }
      debugBakedImages++;
      _pixels += width * height;
    }
    _images[full] = image;
    while (_pixels > most && _images.length > 1) {
      _forget(_images.keys.first);
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Rect.fromLTWH(
        bounds.left,
        bounds.top,
        width / pixelRatio,
        height / pixelRatio,
      ),
      // Pixel for pixel where the picture lies on whole pixels of the
      // screen; smoothed where it does not, as while it jumps, and where an
      // image of the screen is taken smaller than the screen.
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  static void _forget(Object key) {
    final image = _images.remove(key);
    if (image == null) return;
    _pixels -= image.width * image.height;
    image.dispose();
  }

  /// Lets every image go: each is made again when it is next painted.
  static void clear() {
    for (final key in _images.keys.toList()) {
      _forget(key);
    }
  }

  // Out of sight the graphics processor may go, and the images with it.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      clear();
    }
  }

  @override
  void didHaveMemoryPressure() => clear();
}

/// The pixels of the screen per logical pixel where [context] is.
double pixelRatioOf(BuildContext context) =>
    MediaQuery.maybeDevicePixelRatioOf(context) ??
    View.maybeOf(context)?.devicePixelRatio ??
    1.0;

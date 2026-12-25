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
//
// While Color starts, the studio comes first (Color 1.5): each image is a
// drawing of its own, that the engine finished before it showed the window —
// a dozen of them, up to a second on Windows. The first images of the studio
// are drawn outline by outline, then the images come, two at a time.
//
// Where many large pictures come at once — the decors of « Choisis ton
// univers » —, each one takes its turn, one for each image of the screen: the
// panel is there at once, and its pictures appear one after the other.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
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

  /// How long after the first image of the studio the images come.
  static const patience = Duration(milliseconds: 700);

  /// How many images one image of the screen may make while they come.
  static const atATime = 2;

  /// The studio is not there yet, or its images are still coming: what has
  /// none is drawn outline by outline.
  static ValueListenable<bool> get waiting => _waiting;
  static final _waiting = ValueNotifier<bool>(false);

  /// The painters that lay an image paint again when it changes: more images
  /// may come.
  static Listenable get arrivals => _arrivals;
  static final _arrivals = ValueNotifier<int>(0);
  static var _allowed = 0;
  static var _missing = false;

  /// Called by main() before the studio is built, and by nothing else: no
  /// image is made before the studio has been shown.
  static void letStudioComeFirst() {
    _waiting.value = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Timer(patience, _come);
    });
  }

  // Lets two more images be made, until nothing is without its image.
  static void _come() {
    _allowed = atATime;
    _missing = false;
    _arrivals.value++;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _allowed = 0;
        if (_missing) {
          Timer(Duration.zero, _come);
        } else {
          _waiting.value = false;
        }
      })
      ..scheduleFrame();
  }

  // Whether an image that is not there may be made now.
  static bool _mayMake() {
    if (!_waiting.value) return true;
    if (_allowed > 0) {
      _allowed--;
      return true;
    }
    _missing = true;
    return false;
  }

  static var _turn = false;
  static var _turnAsked = false;

  // Whether a picture that waits its turn may be made in this image of the
  // screen; otherwise it is painted again in the next one.
  static bool _takeTurn() {
    if (_turn) {
      _turn = false;
      return true;
    }
    if (!_turnAsked) {
      _turnAsked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _turnAsked = false;
        _turn = true;
        _arrivals.value++;
      });
    }
    return false;
  }

  // In the order of their last use: a map keeps its order.
  static final _images = <Object, ui.Image>{};
  static var _pixels = 0;

  /// Paints in [bounds] of [canvas] what [draw] draws in a box of that
  /// size, from an image made at [pixelRatio] pixels per unit of [canvas]
  /// and kept under [key], which must name all that changes the drawing.
  ///
  /// Given [meanwhile], the picture waits its turn when it has no image yet,
  /// and [meanwhile] is painted in its place; its painter must listen to
  /// [arrivals].
  static void paint(
    Canvas canvas,
    Object key,
    Rect bounds,
    double pixelRatio,
    void Function(Canvas canvas, Size size) draw, {
    void Function(Canvas canvas, Rect bounds)? meanwhile,
  }) {
    if (bounds.isEmpty) return;
    final width = (bounds.width * pixelRatio).ceil();
    final height = (bounds.height * pixelRatio).ceil();
    final full = (key, width, height);
    if (!debugBakePictures ||
        !pixelRatio.isFinite ||
        pixelRatio <= 0 ||
        width * height > largest ||
        (meanwhile == null && !_images.containsKey(full) && !_mayMake())) {
      canvas.save();
      canvas.translate(bounds.left, bounds.top);
      draw(canvas, bounds.size);
      canvas.restore();
      return;
    }
    if (meanwhile != null && !_images.containsKey(full) && !_takeTurn()) {
      meanwhile(canvas, bounds);
      return;
    }
    if (!_watching) {
      _watching = true;
      WidgetsBinding.instance.addObserver(_instance);
    }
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

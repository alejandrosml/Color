// SPDX-License-Identifier: MIT
// The net under Color: an error that nobody foresaw is kept in the journal
// (error_journal.dart), and what could not be shown says so gently, in place
// of the grey box of the framework. An error that nothing shows says nothing
// to the child: the drawing goes on.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'error_journal.dart';
import 'language.dart';
import 'studio_colors.dart';
import 'studio_questions.dart' show colorVersion;
import 'studio_theme.dart';

/// Called by main(), and by nothing else: a test keeps the handlers of the
/// framework.
void watchForErrors() {
  errorJournal = ErrorJournal.inColorFolder(version: colorVersion);
  // Each handler of before is still called: what the console says of an
  // error does not change.
  final shown = FlutterError.onError;
  FlutterError.onError = (details) {
    if (!details.silent) errorJournal.note(details.exception, details.stack);
    shown?.call(details);
  };
  final dispatcher = PlatformDispatcher.instance;
  final caught = dispatcher.onError;
  dispatcher.onError = (error, stack) {
    errorJournal.note(error, stack);
    return caught?.call(error, stack) ?? false;
  };
  // Whoever writes Color needs the red box, and what it says.
  if (!kDebugMode) ErrorWidget.builder = softErrorBox;
}

/// What stands in place of something that could not be built.
@visibleForTesting
Widget softErrorBox(FlutterErrorDetails details) => SoftErrorBox();

/// A box of the colour of the panels, with a sentence. It is built where
/// something has just failed: it asks nothing of what stands around it, a
/// theme or a direction of reading, and takes any room, even none or one
/// without end, as the red box of the framework does.
class SoftErrorBox extends LeafRenderObjectWidget {
  /// A new one each time, as that of the framework: it is painted in the
  /// language and the universe of the moment.
  SoftErrorBox() : super(key: UniqueKey());

  @override
  RenderSoftError createRenderObject(BuildContext context) => RenderSoftError();
}

class RenderSoftError extends RenderBox {
  static const _wanted = Size(320, 120);
  static const _margin = 12.0;

  static String get _sentence => tr(
    'Cette partie de Color ne peut pas s’afficher. Demande à un adulte de '
    'fermer Color, puis de le rouvrir.',
  );

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_wanted);

  @override
  double computeMaxIntrinsicWidth(double height) => _wanted.width;

  @override
  double computeMinIntrinsicHeight(double width) => _wanted.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _wanted.height;

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..label = _sentence
      ..textDirection = TextDirection.ltr;
  }

  static TextPainter _laidOut(double letters, double width) => TextPainter(
    text: TextSpan(
      text: _sentence,
      style: TextStyle(
        color: studioInk,
        fontFamily: studioFontFamily,
        fontFamilyFallback: studioFontFallback,
        fontSize: letters,
        height: 1.35,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width);

  @override
  void paint(PaintingContext context, Offset offset) {
    try {
      final canvas = context.canvas;
      final box = offset & size;
      canvas.drawRect(box, Paint()..color = studioSurface);
      canvas.drawRect(
        box.deflate(.5),
        Paint()
          ..color = studioLine
          ..style = PaintingStyle.stroke,
      );
      final room = box.deflate(_margin);
      if (room.width <= 0 || room.height <= 0) return;
      // The letters the person asked for, or the largest that fit; a box too
      // small for words is a quiet place in the colour of the others.
      final asked = 17 * PlatformDispatcher.instance.textScaleFactor;
      for (final letters in [asked, 17.0, 15.0, 13.0]) {
        final text = _laidOut(letters, math.min(room.width, letters * 25));
        final fits =
            text.height <= room.height && text.minIntrinsicWidth <= room.width;
        if (fits) {
          text.paint(canvas, room.center - text.size.center(Offset.zero));
        }
        text.dispose();
        if (fits) return;
      }
    } catch (_) {
      // Nothing painted is better than one more error.
    }
  }
}

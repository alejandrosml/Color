// SPDX-License-Identifier: MIT
// Written by core/tools/svg_to_dart.py from the SVG files of the tools
// (core/art/interface, Color 1.3): each function draws its file shape
// for shape, in its grid of 64 units, for a core without its catalogue.
// Do not edit: make the pictures again, then run the script.
import 'dart:ui';

/// pinceau.svg
void paintBrushPicture(Canvas canvas) {
  canvas.save();
  canvas.translate(28.97, 28.29);
  canvas.scale(1.2101, 1.2101);
  canvas.save();
  canvas.rotate(-0.7854);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-4.6, 5.0, 9.2, 27.0),
      const Radius.circular(4.6),
    ),
    _fill(0xff2d7ff9),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-4.6, 5.0, 4.0, 27.0),
      const Radius.circular(2.0),
    ),
    _fill(0xff6aa8ff),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-6.4, -5.0, 12.8, 11.0),
      const Radius.circular(1.6),
    ),
    _fill(0xffc3ccd6),
  );
  canvas.drawRect(
    const Rect.fromLTWH(-6.4, -1.0, 12.8, 2.4),
    _fill(0xff8f9ba8),
  );
  {
    final path = Path()
      ..moveTo(-6.4, -5.0)
      ..cubicTo(-8.6, -13.0, -3.4, -19.0, 0.0, -27.0)
      ..cubicTo(3.4, -19.0, 8.6, -13.0, 6.4, -5.0)
      ..close();
    canvas.drawPath(path, _fill(0xff1b4fa8));
  }
  {
    final path = Path()
      ..moveTo(-2.4, -8.0)
      ..cubicTo(-3.4, -13.0, -1.4, -17.0, 0.0, -21.0);
    canvas.drawPath(
      path,
      _stroke(0xff6aa8ff, 2.0, StrokeCap.round, StrokeJoin.miter),
    );
  }
  canvas.restore();
  canvas.restore();
}

/// ligne.svg
void paintLinePicture(Canvas canvas) {
  canvas.save();
  canvas.translate(30.46, 30.46);
  canvas.scale(0.878, 0.878);
  canvas.save();
  canvas.rotate(-0.7854);
  {
    final path = Path()
      ..moveTo(-27.0, -10.0)
      ..lineTo(27.0, -10.0);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 5.0, StrokeCap.round, StrokeJoin.miter),
    );
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-29.0, -1.0, 58.0, 19.0),
      const Radius.circular(2.6),
    ),
    _fill(0xff2fbf8a),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-29.0, -1.0, 58.0, 10.5),
      const Radius.circular(2.6),
    ),
    _fill(0xff8fe6c4),
  );
  canvas.drawRect(
    const Rect.fromLTWH(-29.0, 6.0, 58.0, 3.5),
    _fill(0xff8fe6c4),
  );
  {
    final path = Path()
      ..moveTo(-24.0, 1.2)
      ..lineTo(-24.0, 9.2);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(-20.0, 1.2)
      ..lineTo(-20.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(-16.0, 1.2)
      ..lineTo(-16.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(-12.0, 1.2)
      ..lineTo(-12.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(-8.0, 1.2)
      ..lineTo(-8.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(-4.0, 1.2)
      ..lineTo(-4.0, 9.2);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(0.0, 1.2)
      ..lineTo(0.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(4.0, 1.2)
      ..lineTo(4.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(8.0, 1.2)
      ..lineTo(8.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(12.0, 1.2)
      ..lineTo(12.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(16.0, 1.2)
      ..lineTo(16.0, 9.2);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(20.0, 1.2)
      ..lineTo(20.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(24.0, 1.2)
      ..lineTo(24.0, 5.6);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xff0c6b45, 1.5, StrokeCap.round, StrokeJoin.miter),
    );
  }
  canvas.drawCircle(const Offset(23.5, 13.0), 2.3, _fill(0xffe9fbf3));
  canvas.restore();
  canvas.restore();
}

/// rectangle.svg
void paintRectanglePicture(Canvas canvas) {
  canvas.save();
  canvas.translate(4.76, 4.76);
  canvas.scale(0.973, 0.973);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(6.0, 12.0, 44.0, 32.0),
      const Radius.circular(4.0),
    ),
    _fill(0xfff28c28),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(6.0, 12.0, 44.0, 9.0),
      const Radius.circular(4.0),
    ),
    _fill(0xffffb066),
  );
  canvas.drawRect(const Rect.fromLTWH(6.0, 17.0, 44.0, 4.0), _fill(0xffffb066));
  canvas.drawCircle(const Offset(6.0, 12.0), 5.4, _fill(0xffd9541a));
  canvas.drawCircle(const Offset(50.0, 44.0), 5.4, _fill(0xffd9541a));
  canvas.restore();
}

/// ovale.svg
void paintEllipsePicture(Canvas canvas) {
  canvas.save();
  canvas.translate(2.78, 2.78);
  canvas.scale(1.0435, 1.0435);
  canvas.drawOval(
    Rect.fromCenter(
      center: const Offset(28.0, 28.0),
      width: 48.0,
      height: 32.0,
    ),
    _fill(0xffffc145),
  );
  {
    final path = Path()
      ..moveTo(12.0, 22.0)
      ..cubicTo(17.0, 15.0, 27.0, 13.0, 34.0, 13.6);
    canvas.drawPath(
      path,
      _stroke(0xffffe08a, 4.0, StrokeCap.round, StrokeJoin.miter),
    );
  }
  canvas.drawCircle(const Offset(7.0, 14.0), 4.6, _fill(0xffd9541a));
  canvas.drawCircle(const Offset(49.0, 42.0), 4.6, _fill(0xffd9541a));
  canvas.restore();
}

/// texte.svg
void paintTextPicture(Canvas canvas) {
  canvas.save();
  canvas.translate(-16.49, -14.86);
  canvas.scale(1.2414, 1.2414);
  {
    final path = Path()
      ..moveTo(19.0, 58.0)
      ..lineTo(34.5, 17.0)
      ..lineTo(43.5, 17.0)
      ..lineTo(59.0, 58.0)
      ..lineTo(49.0, 58.0)
      ..lineTo(46.2, 49.5)
      ..lineTo(31.8, 49.5)
      ..lineTo(29.0, 58.0)
      ..close()
      ..moveTo(34.6, 41.5)
      ..lineTo(43.4, 41.5)
      ..lineTo(39.0, 28.5)
      ..close();
    path.fillType = PathFillType.evenOdd;
    canvas.drawPath(path, _fill(0xff7a5cd6));
    canvas.drawPath(
      path,
      _stroke(0xff7a5cd6, 2.0, StrokeCap.butt, StrokeJoin.round),
    );
  }
  {
    final path = Path()
      ..moveTo(22.0, 58.0)
      ..lineTo(36.0, 21.0);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xffa892f0, 2.4, StrokeCap.round, StrokeJoin.miter),
    );
  }
  canvas.restore();
}

/// tampon.svg
void paintStampPicture(Canvas canvas) {
  canvas.save();
  canvas.translate(-13.35, -10.17);
  canvas.scale(1.1339, 1.1339);
  canvas.drawCircle(const Offset(40.0, 23.0), 9.5, _fill(0xffe2504c));
  {
    final path = Path()
      ..moveTo(35.0, 30.0)
      ..lineTo(45.0, 30.0)
      ..lineTo(48.0, 42.0)
      ..lineTo(32.0, 42.0)
      ..close();
    canvas.drawPath(path, _fill(0xffb93633));
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(22.0, 41.0, 36.0, 10.0),
      const Radius.circular(3.4),
    ),
    _fill(0xffe2504c),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(24.0, 50.0, 32.0, 3.6),
      const Radius.circular(1.2),
    ),
    _fill(0xff7c2523),
  );
  {
    final path = Path()
      ..moveTo(27.0, 59.5)
      ..lineTo(53.0, 59.5);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      _dashed(path, const [1.0, 5.4]),
      _stroke(0xffe2504c, 2.6, StrokeCap.round, StrokeJoin.miter),
    );
  }
  canvas.drawCircle(const Offset(37.0, 20.0), 2.6, _fill(0xffffb0ad));
  canvas.restore();
}

/// remplir.svg
void paintFillPicture(Canvas canvas) {
  canvas.save();
  canvas.translate(-15.06, -10.17);
  canvas.scale(1.1339, 1.1339);
  canvas.save();
  canvas.translate(40.0, 42.0);
  canvas.rotate(0.1396);
  canvas.translate(-40.0, -42.0);
  {
    final path = Path()
      ..moveTo(24.0, 30.0)
      ..arcToPoint(
        const Offset(56.0, 30.0),
        radius: const Radius.elliptical(16.0, 15.0),
        rotation: 0.0,
        largeArc: false,
        clockwise: true,
      );
    canvas.drawPath(
      path,
      _stroke(0xff8f9ba8, 3.0, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(22.0, 30.0)
      ..lineTo(58.0, 30.0)
      ..lineTo(54.0, 57.0)
      ..arcToPoint(
        const Offset(51.0, 59.6),
        radius: const Radius.elliptical(3.0, 3.0),
        rotation: 0.0,
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(29.0, 59.6)
      ..arcToPoint(
        const Offset(26.0, 57.0),
        radius: const Radius.elliptical(3.0, 3.0),
        rotation: 0.0,
        largeArc: false,
        clockwise: true,
      )
      ..close();
    canvas.drawPath(path, _fill(0xff12a5a5));
  }
  {
    final path = Path()
      ..moveTo(22.0, 30.0)
      ..lineTo(31.0, 30.0)
      ..lineTo(33.0, 59.6)
      ..lineTo(29.0, 59.6)
      ..arcToPoint(
        const Offset(26.0, 57.0),
        radius: const Radius.elliptical(3.0, 3.0),
        rotation: 0.0,
        largeArc: false,
        clockwise: true,
      )
      ..close();
    canvas.drawPath(path, _fill(0xff5fd0cf));
  }
  canvas.drawOval(
    Rect.fromCenter(
      center: const Offset(40.0, 30.0),
      width: 36.0,
      height: 11.2,
    ),
    _fill(0xff0b6f70),
  );
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(40.0, 30.8), width: 29.2, height: 7.6),
    _fill(0xffff5fa2),
  );
  {
    final path = Path()
      ..moveTo(47.0, 33.0)
      ..cubicTo(47.0, 33.0, 52.6, 34.0, 52.6, 33.0)
      ..lineTo(52.6, 42.0)
      ..arcToPoint(
        const Offset(47.0, 42.0),
        radius: const Radius.elliptical(2.8, 2.8),
        rotation: 0.0,
        largeArc: false,
        clockwise: true,
      )
      ..close();
    canvas.drawPath(path, _fill(0xffff5fa2));
  }
  canvas.restore();
  canvas.restore();
}

/// gomme.svg
void paintEraserPicture(Canvas canvas) {
  canvas.save();
  canvas.translate(-11.48, -11.27);
  canvas.scale(1.1077, 1.1077);
  canvas.save();
  canvas.translate(40.0, 37.0);
  canvas.rotate(-0.5585);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-23.0, -11.0, 46.0, 22.0),
      const Radius.circular(5.0),
    ),
    _fill(0xfff58fb0),
  );
  {
    final path = Path()
      ..moveTo(-4.0, -11.0)
      ..lineTo(18.0, -11.0)
      ..arcToPoint(
        const Offset(23.0, -6.0),
        radius: const Radius.elliptical(5.0, 5.0),
        rotation: 0.0,
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(23.0, 6.0)
      ..arcToPoint(
        const Offset(18.0, 11.0),
        radius: const Radius.elliptical(5.0, 5.0),
        rotation: 0.0,
        largeArc: false,
        clockwise: true,
      )
      ..lineTo(-4.0, 11.0)
      ..close();
    canvas.drawPath(path, _fill(0xff3f7fe0));
  }
  {
    final path = Path()
      ..moveTo(3.0, -11.0)
      ..lineTo(3.0, 11.0);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xffffffff, 3.0, StrokeCap.butt, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(-18.0, -6.4)
      ..lineTo(-9.0, -6.4);
    canvas.drawPath(path, _fill(0xff000000));
    canvas.drawPath(
      path,
      _stroke(0xffffd0de, 2.6, StrokeCap.round, StrokeJoin.miter),
    );
  }
  canvas.restore();
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(15.0, 56.0, 5.0, 3.0),
      const Radius.circular(1.5),
    ),
    _fill(0xfff58fb0),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(24.0, 58.0, 6.0, 3.0),
      const Radius.circular(1.5),
    ),
    _fill(0xfff58fb0),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(34.0, 56.6, 4.0, 3.0),
      const Radius.circular(1.5),
    ),
    _fill(0xfff58fb0),
  );
  canvas.restore();
}

/// choisir.svg
void paintSelectPicture(Canvas canvas) {
  canvas.save();
  canvas.translate(-17.66, -19.05);
  canvas.scale(1.2414, 1.2414);
  {
    final path = Path()
      ..moveTo(26.0, 24.0)
      ..lineTo(54.0, 24.0)
      ..arcToPoint(
        const Offset(57.0, 27.0),
        radius: const Radius.elliptical(3.0, 3.0),
        clockwise: true,
      )
      ..lineTo(57.0, 55.0)
      ..arcToPoint(
        const Offset(54.0, 58.0),
        radius: const Radius.elliptical(3.0, 3.0),
        clockwise: true,
      )
      ..lineTo(26.0, 58.0)
      ..arcToPoint(
        const Offset(23.0, 55.0),
        radius: const Radius.elliptical(3.0, 3.0),
        clockwise: true,
      )
      ..lineTo(23.0, 27.0)
      ..arcToPoint(
        const Offset(26.0, 24.0),
        radius: const Radius.elliptical(3.0, 3.0),
        clockwise: true,
      )
      ..close();
    canvas.drawPath(path, _fill(0xffe8eef5));
    canvas.drawPath(
      _dashed(path, const [5.4, 4.2]),
      _stroke(0xff44566c, 3.0, StrokeCap.round, StrokeJoin.miter),
    );
  }
  {
    final path = Path()
      ..moveTo(40.0, 31.0)
      ..lineTo(42.7, 37.88)
      ..lineTo(50.08, 38.32)
      ..lineTo(44.37, 43.02)
      ..lineTo(46.23, 50.18)
      ..lineTo(40.0, 46.2)
      ..lineTo(33.77, 50.18)
      ..lineTo(35.63, 43.02)
      ..lineTo(29.92, 38.32)
      ..lineTo(37.3, 37.88)
      ..close();
    canvas.drawPath(path, _fill(0xffffb400));
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(19.6, 20.6, 7.0, 7.0),
      const Radius.circular(1.4),
    ),
    _fill(0xffffffff),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(19.6, 20.6, 7.0, 7.0),
      const Radius.circular(1.4),
    ),
    _stroke(0xff44566c, 2.4, StrokeCap.butt, StrokeJoin.miter),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(53.4, 20.6, 7.0, 7.0),
      const Radius.circular(1.4),
    ),
    _fill(0xffffffff),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(53.4, 20.6, 7.0, 7.0),
      const Radius.circular(1.4),
    ),
    _stroke(0xff44566c, 2.4, StrokeCap.butt, StrokeJoin.miter),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(19.6, 54.4, 7.0, 7.0),
      const Radius.circular(1.4),
    ),
    _fill(0xffffffff),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(19.6, 54.4, 7.0, 7.0),
      const Radius.circular(1.4),
    ),
    _stroke(0xff44566c, 2.4, StrokeCap.butt, StrokeJoin.miter),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(53.4, 54.4, 7.0, 7.0),
      const Radius.circular(1.4),
    ),
    _fill(0xffffffff),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(53.4, 54.4, 7.0, 7.0),
      const Radius.circular(1.4),
    ),
    _stroke(0xff44566c, 2.4, StrokeCap.butt, StrokeJoin.miter),
  );
  canvas.restore();
}

Paint _fill(int argb) => Paint()..color = Color(argb);

Paint _stroke(int argb, double width, StrokeCap cap, StrokeJoin join) => Paint()
  ..color = Color(argb)
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = cap
  ..strokeJoin = join;

/// The dashes of [path], cut along each of its contours from its start,
/// as the core cuts them: [pattern] alternates dashes and gaps.
Path _dashed(Path path, List<double> pattern) {
  final dashes = Path();
  for (final metric in path.computeMetrics()) {
    var distance = 0.0;
    var index = 0;
    while (distance < metric.length) {
      final length = pattern[index % pattern.length];
      if (index.isEven) {
        dashes.addPath(
          metric.extractPath(distance, distance + length),
          Offset.zero,
        );
      }
      distance += length;
      index++;
    }
  }
  return dashes;
}

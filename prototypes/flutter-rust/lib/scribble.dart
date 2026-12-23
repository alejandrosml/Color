// SPDX-License-Identifier: MIT
// « Gribouille » (Color 1.5): Color from the age of two. The whole window is
// the sheet; every finger draws, each in its colour; a mouse draws by moving,
// without a press; a tap, or any key of the keyboard, makes a small picture
// appear. There is no button a child could press by mistake: an adult keeps
// a finger on the padlock to leave.
//
// What is drawn joins the document of the studio as soon as a trait ends:
// it is kept if the device stops, and it is an ordinary drawing afterwards.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'draft_stroke.dart';
import 'galets.dart';
import 'gesture_sounds.dart';
import 'language.dart';
import 'rust_document.dart' show DocumentPoint;
import 'stamp_catalog.dart';
import 'stroke_input.dart';
import 'studio_colors.dart';
import 'studio_sounds.dart';
import 'view_transform.dart';
import 'voice.dart';

/// The colours of the fingers, one after the other: seven of the line,
/// those that show well on white.
const scribbleColours = [
  0xe83d48,
  0x3370d1,
  0xeebf4e,
  0x4db266,
  0xef9439,
  0x9385bc,
  0xf4b6cf,
];

/// The pictures of a tap or of a key: simple ones, that take the colour.
const scribbleStamps = [0, 1, 2, 3, 5, 8, 9, 10, 11, 12, 13, 14, 15, 21, 22];

/// The sheet that fills a window of this size: its long side is that of
/// every sheet of Color.
(int, int) scribbleSheet(Size window) {
  const long = 1200;
  final ratio = window.width <= 0 || window.height <= 0
      ? 1.5
      : (window.width / window.height).clamp(.4, 2.5);
  return ratio >= 1
      ? (long, (long / ratio).round())
      : ((long * ratio).round(), long);
}

/// Takes what was drawn; false when the document cannot hold it.
typedef ScribbledTrait = bool Function(
  List<DocumentPoint> points,
  int rgb,
  double width,
);
typedef ScribbledStamp = bool Function(int stamp, Rect box, int rgb);

Route<void> scribbleRoute({
  required Size sheet,
  required ScribbledTrait onTrait,
  required ScribbledStamp onStamp,
  required SoundPlayer? sounds,
  math.Random? random,
}) => PageRouteBuilder<void>(
  transitionDuration: const Duration(milliseconds: 250),
  pageBuilder: (_, _, _) => ScribblePage(
    sheet: sheet,
    onTrait: onTrait,
    onStamp: onStamp,
    sounds: sounds,
    random: random,
  ),
  transitionsBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
);

/// A trait that a finger draws, or the mouse that moves.
class _Trait {
  _Trait(DocumentPoint first, this.rgb, this.width, this.from, this.since)
    : points = [first],
      drawn = DraftStroke(first);
  final int rgb;
  final double width;

  /// Where and when it began on the screen: a tap, or not.
  final Offset from;
  final Duration since;
  List<DocumentPoint> points;
  DraftStroke drawn;
  double travel = 0;
  late Offset at = from;

  void paint(Canvas canvas) {
    final paint = Paint()
      ..color = Color(0xff000000 | rgb)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (points.length == 1) {
      canvas.drawCircle(
        Offset(points.single.x, points.single.y),
        width / 2,
        Paint()..color = paint.color,
      );
      return;
    }
    for (final piece in drawn.pieces) {
      canvas.drawPath(piece, paint);
    }
  }
}

/// A picture that a tap posed, or a finished trait.
typedef _Mark = void Function(Canvas canvas);

class ScribblePage extends StatefulWidget {
  const ScribblePage({
    super.key,
    required this.sheet,
    required this.onTrait,
    required this.onStamp,
    required this.sounds,
    this.random,
  });

  /// The size of the document, in its own units.
  final Size sheet;
  final ScribbledTrait onTrait;
  final ScribbledStamp onStamp;

  /// Null when the adult switched the sounds off.
  final SoundPlayer? sounds;
  final math.Random? random;

  @override
  State<ScribblePage> createState() => ScribblePageState();
}

@visibleForTesting
class ScribblePageState extends State<ScribblePage>
    with SingleTickerProviderStateMixin {
  /// How long an adult keeps a finger on the padlock.
  static const holding = Duration(milliseconds: 1600);

  /// A finger lifted before this time, and that hardly moved, tapped.
  static const _tapTime = Duration(milliseconds: 350);
  static const _tapReach = 14.0;

  /// A mouse that stops for this long has finished its trait.
  static const _hoverRest = Duration(milliseconds: 450);

  /// A trait longer than this goes on in another one: what is drawn is
  /// kept as it goes.
  static const _longest = 1200;

  /// A key held down does not cover the sheet.
  static const _betweenKeys = Duration(milliseconds: 160);

  /// Marks painted one by one before they are painted once for all.
  static const _loose = 24;

  static const _stampSide = 150.0;

  late final math.Random _random = widget.random ?? math.Random();
  late final AnimationController _leaving = AnimationController(
    vsync: this,
    duration: holding,
  )..addStatusListener(_held);
  late final GestureSounds _gesture = GestureSounds(
    (sound) => widget.sounds?.play(sound),
  );

  final _repaint = ValueNotifier(0);
  final _fingers = <int, _Trait>{};
  _Trait? _hover;
  Timer? _hoverEnd;
  int? _heard;
  bool _left = false;
  int _turn = 0;
  bool _telling = true;
  Timer? _told;
  final _sinceKey = Stopwatch()..start();
  ViewTransform? _view;
  double _ratio = 1;

  /// What is finished: painted once in [_baked], but for the last ones.
  ui.Image? _baked;
  final _marks = <_Mark>[];

  @override
  void initState() {
    super.initState();
    _tell();
  }

  @override
  void dispose() {
    _hoverEnd?.cancel();
    _told?.cancel();
    _gesture.dispose();
    _leaving.dispose();
    _repaint.dispose();
    _baked?.dispose();
    super.dispose();
  }

  void _tell() {
    _told?.cancel();
    if (!_telling) setState(() => _telling = true);
    _told = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _telling = false);
    });
  }

  // --- The traits ------------------------------------------------------------

  int _nextColour() => scribbleColours[_turn++ % scribbleColours.length];

  DocumentPoint _point(Offset at) {
    final point = _view!.toDocument(at.dx, at.dy, clampToPage: true);
    return DocumentPoint(point.x, point.y);
  }

  _Trait _begin(Offset at, Duration time) => _Trait(
    _point(at),
    _nextColour(),
    16 + _random.nextInt(18) * 1.0,
    at,
    time,
  );

  /// The trait goes on; the one that goes on after it when it is long.
  _Trait _goOn(_Trait trait, Offset at) {
    final moved = (at - trait.at).distance;
    if (moved < unseenMovePixels) return trait;
    trait
      ..travel += moved
      ..at = at;
    final point = _point(at);
    trait.points.add(point);
    trait.drawn.lineTo(point);
    _repaint.value++;
    if (trait.points.length < _longest) return trait;
    _keep(trait);
    return _Trait(point, trait.rgb, trait.width, at, trait.since)
      ..travel = trait.travel;
  }

  /// A finished trait joins the document.
  void _keep(_Trait trait) {
    final kept = trait.points.length <= 2
        ? trait.points
        : [
            for (final index in simplifiedIndices(
              [for (final point in trait.points) point.x],
              [for (final point in trait.points) point.y],
              simplifyPixels / (_view?.scale ?? 1),
            ))
              trait.points[index],
          ];
    if (widget.onTrait(kept, trait.rgb, trait.width)) _mark(trait.paint);
    _repaint.value++;
  }

  void _down(PointerDownEvent event) {
    _endHover();
    // The page fades away: nothing new is begun on it.
    if (_left || _fingers.length >= 12) return;
    _fingers[event.pointer] = _begin(event.localPosition, event.timeStamp);
    if (_heard == null) {
      _heard = event.pointer;
      _gesture.touch(SoundVoice.brush, event.localPosition, event.timeStamp);
    }
    _repaint.value++;
  }

  void _move(PointerMoveEvent event) {
    final trait = _fingers[event.pointer];
    if (trait == null) return;
    _fingers[event.pointer] = _goOn(trait, event.localPosition);
    if (_heard == event.pointer) {
      _gesture.travel(event.localPosition, event.timeStamp);
    }
  }

  void _up(PointerEvent event) {
    final trait = _fingers.remove(event.pointer);
    if (_heard == event.pointer) {
      _heard = null;
      _gesture.lift();
    }
    if (trait == null) return;
    if (event is PointerUpEvent &&
        trait.travel < _tapReach &&
        event.timeStamp - trait.since < _tapTime) {
      _pose(trait.points.first, trait.rgb);
      return;
    }
    _keep(trait);
  }

  void _hovered(PointerHoverEvent event) {
    if (_left || event.kind != PointerDeviceKind.mouse || _fingers.isNotEmpty) {
      return;
    }
    final trait = _hover;
    if (trait == null) {
      _hover = _begin(event.localPosition, event.timeStamp);
      _gesture.touch(SoundVoice.brush, event.localPosition, event.timeStamp);
    } else {
      _hover = _goOn(trait, event.localPosition);
      _gesture.travel(event.localPosition, event.timeStamp);
    }
    _hoverEnd?.cancel();
    _hoverEnd = Timer(_hoverRest, _endHover);
  }

  void _endHover() {
    _hoverEnd?.cancel();
    final trait = _hover;
    _hover = null;
    if (trait == null) return;
    _gesture.lift();
    // A mouse that only shivered drew nothing.
    if (trait.travel >= _tapReach) _keep(trait);
    if (mounted) _repaint.value++;
  }

  /// The fingers that still draw when the adult leaves: their traits are
  /// kept as they are, before the page goes. Later, the studio below could
  /// not take them.
  void _finishAll() {
    _endHover();
    final traits = [..._fingers.values];
    _fingers.clear();
    traits.forEach(_keep);
  }

  // --- The pictures ----------------------------------------------------------

  void _pose(DocumentPoint at, int rgb) {
    final id = scribbleStamps[_random.nextInt(scribbleStamps.length)];
    final half = _stampSide / 2;
    final sheet = widget.sheet;
    final box = Rect.fromCenter(
      center: Offset(
        at.x.clamp(half, math.max(half, sheet.width - half)),
        at.y.clamp(half, math.max(half, sheet.height - half)),
      ),
      width: _stampSide,
      height: _stampSide,
    );
    if (!widget.onStamp(id, box, rgb)) return;
    final StampArt art;
    try {
      art = StampCatalog.instance.stamps.firstWhere((stamp) => stamp.id == id);
    } catch (_) {
      return;
    }
    _mark((canvas) => art.paint(canvas, box, rgb));
    widget.sounds?.play(StudioSound.stamp);
    speak(art.label);
    _repaint.value++;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) _hold();
      if (event is KeyUpEvent) _release();
      return KeyEventResult.handled;
    }
    final keyboard = HardwareKeyboard.instance;
    if (_left ||
        event is KeyUpEvent ||
        keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        _sinceKey.elapsed < _betweenKeys) {
      return KeyEventResult.handled;
    }
    _sinceKey.reset();
    _pose(
      DocumentPoint(
        _random.nextDouble() * widget.sheet.width,
        _random.nextDouble() * widget.sheet.height,
      ),
      _nextColour(),
    );
    return KeyEventResult.handled;
  }

  void _mark(_Mark mark) {
    _marks.add(mark);
    if (_marks.length <= _loose || !mounted) return;
    // Painted once, in one image the size of the sheet on the screen.
    final scale = (_view?.scale ?? 1) * _ratio;
    final width = (widget.sheet.width * scale).ceil().clamp(1, 8192);
    final height = (widget.sheet.height * scale).ceil().clamp(1, 8192);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(width / widget.sheet.width, height / widget.sheet.height);
    _paintFinished(canvas);
    final picture = recorder.endRecording();
    final before = _baked;
    _baked = picture.toImageSync(width, height);
    picture.dispose();
    before?.dispose();
    _marks.clear();
  }

  void _paintFinished(Canvas canvas) {
    final baked = _baked;
    if (baked != null) {
      canvas.drawImageRect(
        baked,
        Offset.zero & Size(baked.width.toDouble(), baked.height.toDouble()),
        Offset.zero & widget.sheet,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    for (final mark in _marks) {
      mark(canvas);
    }
  }

  void _paint(Canvas canvas, Size size) {
    final view = _view;
    if (view == null) return;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = Colors.white)
      ..save()
      ..translate(view.left, view.top)
      ..scale(view.scale)
      ..clipRect(Offset.zero & widget.sheet);
    _paintFinished(canvas);
    for (final trait in _fingers.values) {
      trait.paint(canvas);
    }
    _hover?.paint(canvas);
    canvas.restore();
  }

  // --- The padlock -----------------------------------------------------------

  void _hold() => _leaving.forward();

  void _release() {
    if (_leaving.isCompleted) return;
    // A press too short: it says what to do.
    _leaving.reverse();
    _tell();
  }

  void _held(AnimationStatus status) {
    if (status == AnimationStatus.completed) _leave();
  }

  void _leave() {
    if (!mounted || _left) return;
    _left = true;
    _finishAll();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    _ratio = MediaQuery.devicePixelRatioOf(context);
    final padding = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: false,
      child: Focus(
        autofocus: true,
        onKeyEvent: _key,
        child: Material(
          color: Colors.white,
          child: Stack(
            children: [
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, room) {
                    _view = ViewTransform.fit(
                      viewWidth: room.maxWidth,
                      viewHeight: room.maxHeight,
                      documentWidth: widget.sheet.width,
                      documentHeight: widget.sheet.height,
                      padding: 0,
                    );
                    return Semantics(
                      label: tr('Feuille à gribouiller'),
                      child: Listener(
                        key: const Key('scribbleSheet'),
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: _down,
                        onPointerMove: _move,
                        onPointerUp: _up,
                        onPointerCancel: _up,
                        onPointerHover: _hovered,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: _ScribblePainter(_paint, _repaint),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (_telling)
                Positioned(
                  top: padding.top + 18,
                  left: 24,
                  right: 96,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        key: const Key('scribbleNote'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: studioInk.withValues(alpha: .86),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Text(
                          tr(
                            'Pour sortir, un adulte garde le doigt sur le cadenas.',
                          ),
                          textAlign: TextAlign.center,
                          style: galetText(16, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: padding.top + 12,
                right: padding.right + 12,
                child: _padlock(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _padlock() => Semantics(
    button: true,
    label: tr('Sortir du mode gribouille : garder le doigt appuyé'),
    onTap: _tell,
    onLongPress: _leave,
    child: Listener(
      key: const Key('scribbleLock'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _hold(),
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: SizedBox.square(
        dimension: 60,
        child: AnimatedBuilder(
          animation: _leaving,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: .4 + .6 * _leaving.value,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: studioInk, width: 1.5),
                  ),
                  child: Icon(Icons.lock_outline, color: studioInk, size: 24),
                ),
              ),
              if (_leaving.value > 0)
                SizedBox.square(
                  dimension: 56,
                  child: CircularProgressIndicator(
                    value: _leaving.value,
                    strokeWidth: 5,
                    color: studioGreen,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ScribblePainter extends CustomPainter {
  _ScribblePainter(this._paint, Listenable repaint) : super(repaint: repaint);
  final void Function(Canvas canvas, Size size) _paint;

  @override
  void paint(Canvas canvas, Size size) => _paint(canvas, size);

  @override
  bool shouldRepaint(_ScribblePainter old) => true;
}

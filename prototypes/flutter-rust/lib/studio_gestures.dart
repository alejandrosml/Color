// SPDX-License-Identifier: MIT
// The gestures on the sheet: a press, its moves, its release — for the
// mouse, the pen, the finger, and the pointer of the keyboard. What is drawn
// stays a draft here until the release makes it an element of the document,
// in one call to the core.
part of 'main.dart';

mixin _StudioGestures
    on
        _StudioCore,
        _StudioView,
        _StudioSelection,
        _StudioTools,
        _StudioPot,
        _StudioHint {
  // --- What this part asks of the others ---------------------------------

  /// Asks for the text to write at [anchor].
  Future<void> _createText(DocumentPoint anchor);

  // -------------------------------------------------------------------------

  @override
  void dispose() {
    _bounceTimer?.cancel();
    super.dispose();
  }

  List<DocumentPoint> get _draft => _drafting.points;
  set _draft(List<DocumentPoint> points) {
    _drafting.points = points;
    // A trait that ends lets go what the core kept of it.
    if (points.isEmpty) _drafting.forgetLive();
  }

  DraftStroke? get _draftStroke => _drafting.stroke;
  set _draftStroke(DraftStroke? stroke) => _drafting.stroke = stroke;
  DocumentPoint? _draftRawEnd;

  /// The 1€ filter of a trait drawn with a finger or a pen, whose samples
  /// tremble; null for a mouse or a trackpad, which do not.
  OneEuroFilter? _steady;

  /// The string of « Trait tranquille », for the trait in progress.
  StringStabilizer? _string;

  /// Where the pointer of a filtered trait is, as it is: the trait ends
  /// there, not where its filter was.
  DocumentPoint? _draftSeen;
  // The press in progress ends the shape that the anchor started.
  bool _draftFromAnchor = false;
  // Where the press in progress began on the screen and how far the pointer
  // went from there: a click is told from a drag on the screen, where the
  // hand moves, not in the units of the sheet.
  Offset? _pressPosition;
  double _pressTravel = 0;
  bool _pressByTouch = false;
  // The press in progress began on the element that was already chosen.
  bool _pressOnChosen = false;
  // Stands for the pointer of such a gesture: no real pointer has this
  // number, and every guard that asks « is a gesture in progress? » holds.
  static const _latchPointer = -1;
  double _panTravel = 0;
  // Only a mouse has a pointer that moves without pressing: the press in
  // progress, or the one that took the sheet, was made with one.
  bool _pressByMouse = false;
  bool _panByMouse = false;
  // Where a click has just begun or ended a gesture without a held button,
  // or chosen an element. For a moment, a second press at that place is the
  // same click of a hand that pressed twice: it does nothing.
  Offset? _bounceAt;
  Timer? _bounceTimer;
  static const _bounceTime = Duration(milliseconds: 350);
  static const _bounceReach = 24.0;
  VectorKind get _draftKind => _drafting.kind;
  set _draftKind(VectorKind kind) => _drafting.kind = kind;
  // The pencil of a shape is heard once the press has become a drag; a
  // shape heard so is not heard again when it is made.
  bool _shapeHeard = false;

  // The pressure of a stylus that measures it, 1 to 255; null for a mouse,
  // a finger, or a pen that does not.
  static int? _pressureOf(PointerEvent event) {
    if (!_isPen(event.kind) || !(event.pressureMax > event.pressureMin)) {
      return null;
    }
    final share =
        ((event.pressure - event.pressureMin) /
                (event.pressureMax - event.pressureMin))
            .clamp(0.0, 1.0);
    return (1 + share * 254).round().clamp(1, 255);
  }

  void _pointerDown(PointerDownEvent event, DocumentViewport viewport) {
    if (_latch != null) {
      // The click that ends what a click began. It does nothing else, and
      // the click that began it, pressed twice, does not end it at once.
      if ((event.buttons & kPrimaryButton) != 0 && !_isBounce(event)) {
        _endLatch();
        _guardBounce(event.localPosition);
      }
      return;
    }
    // A pen that comes down while the hand rests on the screen takes the
    // sheet (D-08): two fingers of the hand that were moving the view stop,
    // and what a finger was doing goes — a trait, a shape, the eraser, a
    // drag — except the first click of a shape, which the pen made.
    if (_isPen(event.kind)) {
      if (_pinching) {
        _pinching = false;
        _endViewGesture();
      }
      if (_pointer != null && _drawingKind == PointerDeviceKind.touch) {
        final anchor = _draftFromAnchor ? _shapeAnchor : null;
        _cancelDraft();
        if (anchor != null) {
          _shapeAnchor = anchor
            ..end = null
            ..rawEnd = null;
        }
      }
    }
    if (_busy ||
        _confirmationOpen ||
        _document == null ||
        _pointer != null ||
        _panPointer != null ||
        _trackpadPointer != null ||
        (event.buttons & (kPrimaryButton | kMiddleMouseButton)) == 0) {
      return;
    }
    // The click that has just ended such a gesture, or chosen an element,
    // pressed twice: no dot, no new trait, and the element is not taken.
    if (_isBounce(event)) return;
    _focus.requestFocus();
    _spaceHeld = HardwareKeyboard.instance.logicalKeysPressed.contains(
      LogicalKeyboardKey.space,
    );
    if (_options.viewControls &&
        (_panning || _spaceHeld || (event.buttons & kMiddleMouseButton) != 0)) {
      _panPointer = event.pointer;
      _panLast = event.localPosition;
      _panStart = event.localPosition;
      _panTravel = 0;
      _panByMouse = event.kind == PointerDeviceKind.mouse;
      return;
    }
    _pressByMouse = event.kind == PointerDeviceKind.mouse;
    _drawingKind = event.kind;
    final onSheet = viewport.contains(
      event.localPosition.dx,
      event.localPosition.dy,
    );
    if (_picking) {
      // Beside the sheet there is no colour to take: the pipette stays
      // ready, and the chosen element stays chosen.
      if (onSheet) {
        _pickColorAt(
          viewport.point(event.localPosition.dx, event.localPosition.dy),
          viewport.scale,
        );
      }
      return;
    }
    if (_tool == StudioTool.eraser) {
      // A glide may start beside the sheet and then cross it.
      setState(() {
        _pointer = event.pointer;
        _erasing = true;
        _eraserLast = event.localPosition;
        _eraserCommitted = false;
        _pressPosition = event.localPosition;
        _pressByTouch = event.kind == PointerDeviceKind.touch;
      });
      // A press erases a dot where it is, and the eraser is heard as it
      // touches the sheet.
      if (onSheet) {
        _gesture.touch(
          SoundVoice.eraser,
          event.localPosition,
          event.timeStamp,
          pressure: _pressureOf(event),
        );
        _rub([
          viewport.point(event.localPosition.dx, event.localPosition.dy),
        ], viewport.scale);
      }
      return;
    }
    if (!onSheet) {
      if (_choosing) setState(() => _setSelection(null));
      return;
    }
    final point = viewport.point(
      event.localPosition.dx,
      event.localPosition.dy,
    );
    if (_tool == StudioTool.fill) {
      if (event.kind == PointerDeviceKind.mouse) {
        // The mouse saw what would be coloured before it clicked.
        _pourHintQuiet = event.localPosition;
        _fillWithSplash(point, viewport.scale, event.position);
        return;
      }
      // A finger or a pen shows it first: the part it would colour is
      // hatched under it, follows it, and takes the paint when it is lifted
      // (Color 1.2).
      _pointer = event.pointer;
      _potHeld = true;
      _potAt = event.localPosition;
      _pressPosition = event.localPosition;
      _pressTravel = 0;
      _pressByTouch = event.kind == PointerDeviceKind.touch;
      return;
    }
    if (_choosing) {
      final found = _objectAt(
        point,
        viewport.scale,
        tolerancePixels: reachPixels(
          touch: event.kind == PointerDeviceKind.touch,
          touchScreen: touchFirst,
        ),
      );
      if (found != null && found != _selectedIndex) _sound(StudioSound.select);
      _pressOnChosen = found != null && found == _selectedIndex;
      _pressPosition = event.localPosition;
      _pressTravel = 0;
      _pressByTouch = event.kind == PointerDeviceKind.touch;
      setState(() {
        final index = found;
        if (index != _selectedIndex) _setSelection(index);
        if (index != null) {
          _pointer = event.pointer;
          _selectionStart = point;
          _selectionDragBounds = _boundsForObject(index, _selectedObject!);
          _selectionOffset.value = Offset.zero;
        }
      });
      return;
    }
    if (!_followVisibleLayer(_document!)) {
      // Nothing drawn now could be seen: say so instead of drawing blind.
      _showProblem(
        StudioProblem.notice(
          _options.layers ? _allLayersHidden : _allLayersHiddenElsewhere,
        ),
      );
      return;
    }
    final kind = _tool.kind;
    if (kind == null) return;
    if (kind == VectorKind.text) {
      // Writing starts when the pointer is released, in its own dialog.
      setState(() {
        _pointer = event.pointer;
        _textAnchor = point;
      });
      return;
    }
    // A shape begun with a click ends where this press is released.
    final anchor = _shapeAnchor?.kind == kind ? _shapeAnchor : null;
    void begin() {
      _pointer = event.pointer;
      _draftKind = kind;
      _draftStamp = _stampId;
      _drafting.stampLook = _stampLook;
      _draftFillRgb = _filled && _tool.drawsFillableShape ? _fillColor : null;
      _pressPosition = event.localPosition;
      _pressTravel = 0;
      _pressByTouch = event.kind == PointerDeviceKind.touch;
      _draftFromAnchor = anchor != null;
      _shapeHeard = false;
      if (anchor != null) {
        anchor
          ..end = null
          ..rawEnd = null;
        _draft = [anchor.start, _shapeEndFrom(anchor.start, point, kind)];
      } else {
        _shapeAnchor = null;
        _draft = kind == VectorKind.stroke ? [point] : [point, point];
      }
      _draftRawEnd = point;
      _draftColor = _color;
      _draftWidth = _width;
      _draftStroke = DraftStroke(_draft.first);
      _draftSeen = null;
      _drafting.resetLook();
      if (kind == VectorKind.stroke) {
        final tool = _strokeTool;
        _drafting.tool = tool;
        _drafting.seed = tool.scatters ? 1 + _seeds.nextInt(1 << 30) : 0;
        if (_tool == StudioTool.magic) _drafting.copies = _copies;
        // The magnet straightens what is drawn: no pressure to keep.
        final pressure = _tool == StudioTool.magnet ? null : _pressureOf(event);
        if (pressure != null) _drafting.pressures = [pressure];
        _markDraft();
      } else if (kind == VectorKind.contour) {
        _drafting.shape = _newShape;
      }
      // A finger trembles, and a pen a little: their samples are smoothed;
      // a mouse is followed as it is.
      _steady =
          kind == VectorKind.stroke &&
              (event.kind == PointerDeviceKind.touch || _isPen(event.kind))
          ? (OneEuroFilter()..filter(
              event.localPosition.dx,
              event.localPosition.dy,
              event.timeStamp,
            ))
          : null;
      _string = kind == VectorKind.stroke && _options.steadyHand
          ? (StringStabilizer()
              ..pull(event.localPosition.dx, event.localPosition.dy))
          : null;
    }

    // Only the sheet changes when a press begins a trait or a shape: it is
    // painted again, and the studio is not built again (F-03). The two
    // clicks of a shape change what the sheet shows of them and what
    // « Annuler » offers: then it is.
    if (anchor != null || _shapeAnchor != null || _draftFromAnchor) {
      setState(() {
        begin();
        _revision++;
      });
    } else {
      begin();
      _canvasRepaint.value++;
    }
    if (kind == VectorKind.stroke) {
      // The magnet draws its shapes with the pencil of the shapes.
      final voice = _tool == StudioTool.magnet
          ? SoundVoice.pencil
          : SoundVoice.of(_drafting.tool);
      _gesture.touch(
        voice,
        event.localPosition,
        event.timeStamp,
        pressure: _pressureOf(event),
        step: _magicStep(voice, viewport.scale),
      );
    }
  }

  /// How far, in logical pixels, the bricks go from one brick heard to the
  /// next — about a brick, two widths of the trait long — and the confetti
  /// from one bubble to the next.
  double _magicStep(SoundVoice voice, double scale) =>
      voice == SoundVoice.confetti
      ? (2.5 * _width * scale).clamp(36.0, 160.0)
      : (2 * _width * scale).clamp(28.0, 140.0);

  // Where a shape that starts at [start] ends when the pointer is at [raw]:
  // Maj straightens a line and squares a rectangle or an oval.
  DocumentPoint _shapeEndFrom(
    DocumentPoint start,
    DocumentPoint raw,
    VectorKind kind,
  ) => shapeEnd(
    start,
    raw,
    kind: kind,
    // A stamp keeps the proportions of its drawing.
    constrain:
        kind == VectorKind.stamp || HardwareKeyboard.instance.isShiftPressed,
    documentWidth: _document!.width.toDouble(),
    documentHeight: _document!.height.toDouble(),
  );

  /// The pointer moves with no button pressed: a shape begun with a click
  /// follows it, to show what the next click would make.
  void _pointerHover(PointerHoverEvent event, DocumentViewport viewport) {
    switch (_latch) {
      case _Latch.pan:
        _panTo(event.localPosition);
        return;
      case _Latch.move:
        _dragSelectionTo(event.localPosition, viewport);
        return;
      case _Latch.stroke:
        _extendDraftTo(
          event.localPosition,
          viewport,
          at: event.timeStamp,
          pressure: _pressureOf(event),
        );
        return;
      case null:
        break;
    }
    final anchor = _shapeAnchor;
    if (anchor == null || _pointer != null) return;
    final position = event.localPosition;
    // Nothing is promised where a click would draw nothing: beside the
    // sheet, while the hand moves the sheet, and on the little circle
    // itself, where a click takes it away.
    if (_busy ||
        _confirmationOpen ||
        _panning ||
        _spaceHeld ||
        !viewport.contains(position.dx, position.dy)) {
      _forgetAnchorEnd();
      return;
    }
    final raw = viewport.point(position.dx, position.dy);
    final away =
        math.sqrt(
          math.pow(raw.x - anchor.start.x, 2) +
              math.pow(raw.y - anchor.start.y, 2),
        ) *
        viewport.scale;
    if (away <= shapeMarkReach(touch: false)) {
      _forgetAnchorEnd();
      return;
    }
    anchor
      ..rawEnd = raw
      ..end = _shapeEndFrom(anchor.start, raw, anchor.kind);
    _canvasRepaint.value++;
  }

  // The pointer left the sheet: the preview of the shape begun with a click
  // goes; its little circle stays.
  @override
  void _forgetAnchorEnd() {
    final anchor = _shapeAnchor;
    if (anchor == null || anchor.end == null) return;
    anchor
      ..end = null
      ..rawEnd = null;
    _canvasRepaint.value++;
  }

  // The sheet follows the hand to [position].
  void _panTo(Offset position) {
    final delta = position - _panLast!;
    _panLast = position;
    _changeView(_view!.panBy(delta.dx, delta.dy));
  }

  // The chosen element follows the pointer to [position], inside the sheet.
  void _dragSelectionTo(Offset position, DocumentViewport viewport) {
    final raw = viewport.point(position.dx, position.dy);
    _selectionOffset.value = clampBoundsMovement(
      _selectionDragBounds!,
      Offset(raw.x - _selectionStart!.x, raw.y - _selectionStart!.y),
      pageWidth: _document!.width.toDouble(),
      pageHeight: _document!.height.toDouble(),
    );
    _canvasRepaint.value++;
  }

  // The trait or the shape in progress reaches [position], at the time [at]
  // of the pointer.
  void _extendDraftTo(
    Offset position,
    DocumentViewport viewport, {
    Duration? at,
    int? pressure,
  }) {
    var place = position;
    final steady = _steady;
    if (steady != null && at != null && _draftKind == VectorKind.stroke) {
      final (x, y) = steady.filter(position.dx, position.dy, at);
      place = Offset(x, y);
      _draftSeen = viewport.point(position.dx, position.dy);
    }
    final string = _string;
    if (string != null && _draftKind == VectorKind.stroke) {
      final (x, y) = string.pull(place.dx, place.dy);
      place = Offset(x, y);
    }
    final raw = viewport.point(place.dx, place.dy);
    _draftRawEnd = raw;
    if (_draftKind == VectorKind.stroke) {
      if (_draft.length >= 100000) return;
      final previous = _draft.last;
      // A move that the eye cannot see is not kept (D-08).
      final dx = (raw.x - previous.x) * viewport.scale;
      final dy = (raw.y - previous.y) * viewport.scale;
      if (dx * dx + dy * dy < unseenMovePixels * unseenMovePixels) return;
      _draft.add(raw);
      _draftStroke!.lineTo(raw);
      final pressures = _drafting.pressures;
      if (pressures != null) pressures.add(pressure ?? pressures.last);
      _markDraft();
      // The tool keeps sounding while it travels on the sheet.
      _gesture.travel(position, at, pressure: pressure);
    } else {
      _draft[1] = _shapeEndFrom(_draft.first, raw, _draftKind);
      _hearPencil(position, at);
    }
    _revision++;
    // Pointer samples repaint the page without rebuilding the toolbars.
    _canvasRepaint.value++;
  }

  // The marks of the trait being drawn, for a tool of 1.1 or a stylus: the
  // core gives those of the new segments only, the first ones never change
  // as the trait grows. A lone dot has marks of its own, made again once
  // the trait leaves it.
  void _markDraft() {
    final drawn = _drafting;
    if (!drawn.tool.paintsMarks && drawn.pressures == null) return;
    final points = drawn.points;
    if (points.isEmpty) return;
    final pressures = drawn.pressures;
    try {
      if (points.length == 1 || drawn.markedSegments == 0) {
        drawn.marks.clear();
      }
      final from = points.length == 1 ? 0 : drawn.markedSegments;
      // The core keeps the trait (Color 1.4): each sample sends its new
      // points alone, and the core reaches the new segments at once.
      var live = drawn.live;
      if (live == null || live.length > points.length) {
        drawn.forgetLive();
        live = drawn.live = RustDocument.liveStroke(
          width: drawn.width,
          rgb: drawn.rgb,
          tool: drawn.tool,
          seed: drawn.seed,
          pressed: pressures != null,
        );
      }
      final marks = live != null && live.addFrom(points, pressures)
          ? live.marks(from)
          : RustDocument.strokeMarks(
              points,
              pressures: pressures == null
                  ? null
                  : Uint8List.fromList(pressures),
              width: drawn.width,
              rgb: drawn.rgb,
              tool: drawn.tool,
              seed: drawn.seed,
              from: from,
            );
      if (marks != null) {
        addLiveMarks(
          drawn.marks,
          marks,
          alongTheTrait: drawn.tool == BrushTool.rainbow,
        );
      }
      drawn.markedSegments = points.length - 1;
    } catch (_) {
      // Without the marks the trait is still drawn when it is finished.
    }
  }

  /// The pencil of a line, a rectangle, an oval or a shape touches the sheet
  /// once the press has become a drag, and is heard while it goes on. A
  /// stamp that is sized by a drag makes no sound before it is posed.
  void _hearPencil(Offset position, Duration? at) {
    if (_draftKind == VectorKind.stamp) return;
    if (_shapeHeard) {
      _gesture.travel(position, at);
      return;
    }
    final pressed = _pressPosition;
    if (pressed == null ||
        at == null ||
        (position - pressed).distance < clickTravel(touch: _pressByTouch)) {
      return;
    }
    _shapeHeard = true;
    _gesture.touch(SoundVoice.pencil, position, at);
  }

  void _pointerMove(PointerEvent event, DocumentViewport viewport) {
    if (_panPointer == event.pointer) {
      final start = _panStart;
      if (start != null) {
        _panTravel = math.max(
          _panTravel,
          (event.localPosition - start).distance,
        );
      }
      _panTo(event.localPosition);
      return;
    }
    if (_pointer == event.pointer && _selectionStart != null) {
      final pressed = _pressPosition;
      if (pressed != null) {
        _pressTravel = math.max(
          _pressTravel,
          (event.localPosition - pressed).distance,
        );
      }
      _dragSelectionTo(event.localPosition, viewport);
      return;
    }
    if (_pointer == event.pointer && _erasing) {
      // The eraser goes in a straight line from one sample to the next: a
      // quick hand jumps over nothing. Beyond the edge of the sheet the
      // core keeps only what can reach it.
      final from = _eraserLast ?? event.localPosition;
      final to = event.localPosition;
      if (from == to) return;
      _eraserLast = to;
      // It is heard while it rubs the sheet, from where it comes onto it,
      // and falls silent beside it.
      if (!viewport.contains(to.dx, to.dy)) {
        _gesture.lift();
      } else if (_gesture.voice == SoundVoice.eraser) {
        _gesture.travel(to, event.timeStamp, pressure: _pressureOf(event));
      } else {
        _gesture.touch(
          SoundVoice.eraser,
          to,
          event.timeStamp,
          pressure: _pressureOf(event),
        );
      }
      _rub([
        viewport.pointBeyond(from.dx, from.dy),
        viewport.pointBeyond(to.dx, to.dy),
      ], viewport.scale);
      return;
    }
    if (_pointer == event.pointer && _potHeld) {
      _potAt = event.localPosition;
      return;
    }
    if (_pointer != event.pointer || _draft.isEmpty) return;
    final pressed = _pressPosition;
    if (pressed != null) {
      _pressTravel = math.max(
        _pressTravel,
        (event.localPosition - pressed).distance,
      );
    }
    _extendDraftTo(
      event.localPosition,
      viewport,
      at: event.timeStamp,
      pressure: _pressureOf(event),
    );
  }

  /// The press that was just released was a click, and the options ask for
  /// gestures without a held button: what the press began goes on with the
  /// pointer until the next click. True when it does. A finger has no
  /// pointer that moves without touching: it keeps its own gestures.
  bool _beginLatch() {
    final pressed = _pressPosition;
    if (!_options.clicksHold ||
        !_pressByMouse ||
        pressed == null ||
        _pressTravel >= clickTravel(touch: false)) {
      return false;
    }
    if (_selectionStart != null) {
      // A click chooses an element; a click on the chosen one takes it.
      if (!_pressOnChosen) {
        // The click that chose it did not mean to move it: the little way
        // a hand trembles while it clicks is not kept.
        _selectionOffset.value = Offset.zero;
        _guardBounce(pressed);
        return false;
      }
      _latch = _Latch.move;
    } else if (_draft.isNotEmpty &&
        _draftKind == VectorKind.stroke &&
        !_erasing &&
        _textAnchor == null) {
      _latch = _Latch.stroke;
    } else {
      return false;
    }
    _guardBounce(pressed);
    _pointer = _latchPointer;
    _pressPosition = null;
    // A trait begun this way was heard when the brush touched the sheet.
    if (_latch != _Latch.stroke) _sound(StudioSound.click);
    setState(() {
      _revision++;
    });
    return true;
  }

  /// The same for the hand that moves the sheet: a click with it takes the
  /// sheet, the next click lets it go.
  bool _beginPanLatch() {
    final pressed = _panStart;
    if (!_options.clicksHold ||
        !_panning ||
        !_panByMouse ||
        pressed == null ||
        _panTravel >= clickTravel(touch: false)) {
      return false;
    }
    _guardBounce(pressed);
    _latch = _Latch.pan;
    _panPointer = _latchPointer;
    _panStart = null;
    _sound(StudioSound.click);
    setState(() {});
    return true;
  }

  /// Ends what a click began and keeps it: the trait is drawn, the element
  /// stays where it is, the sheet where the hand left it. By the next click,
  /// or when the pointer leaves the frame of the sheet.
  void _endLatch() {
    final latch = _latch;
    if (latch == null) return;
    _finishStroke();
    if (latch != _Latch.stroke) _sound(StudioSound.click);
    if (mounted) setState(() {});
  }

  /// A command asked while such a gesture goes on — by a key, a menu, a
  /// button reached without the mouse — first keeps what the gesture has
  /// made, as the next click would. Only Échap gives it up.
  @override
  void _settleLatch() {
    if (_latch != null) _endLatch();
  }

  void _guardBounce(Offset position) {
    _bounceAt = position;
    _bounceTimer?.cancel();
    _bounceTimer = Timer(_bounceTime, () => _bounceAt = null);
  }

  bool _isBounce(PointerDownEvent event) {
    final at = _bounceAt;
    return at != null &&
        _options.clicksHold &&
        event.kind == PointerDeviceKind.mouse &&
        (event.localPosition - at).distance <= _bounceReach;
  }

  /// Ends the gesture in progress, keeping what it has drawn. [released] is
  /// true only when the pointer itself was released: a command that settles
  /// a gesture before it runs (a menu, a key, a dialog) must not open the
  /// text dialog under its own.
  @override
  void _finishStroke({bool released = false}) {
    if (released && _beginLatch()) return;
    // The tool leaves the sheet: what it plays ends by itself.
    _gesture.lift();
    _latch = null;
    _endViewGesture();
    _finishSelectionDrag();
    if (_potHeld) {
      // The finger that held the paint pot is lifted: the paint flows where
      // it was, on the sheet; beside the sheet, and when a command ended
      // the gesture, nothing is poured.
      final at = _potAt;
      final viewport = _keyViewport;
      _potHeld = false;
      _potAt = null;
      _pointer = null;
      _pressPosition = null;
      if (released &&
          at != null &&
          viewport != null &&
          viewport.contains(at.dx, at.dy)) {
        _fillWithSplash(
          viewport.point(at.dx, at.dy),
          viewport.scale,
          _liftedAt,
        );
      }
      return;
    }
    if (_erasing) {
      _endRub();
      _pointer = null;
      return;
    }
    final textAnchor = _textAnchor;
    if (textAnchor != null) {
      _textAnchor = null;
      _pointer = null;
      if (released) unawaited(_createText(textAnchor));
      return;
    }
    if (_draft.isEmpty) return;
    final points = _draft;
    final fromAnchor = _draftFromAnchor;
    final rawEnd = _draftRawEnd;
    final seen = _draftSeen;
    _steady = null;
    _string = null;
    _draftSeen = null;
    // A press that stayed where it began is a click, told on the screen.
    final clicked =
        released && _pressTravel < clickTravel(touch: _pressByTouch);
    _draft = [];
    _draftStroke = null;
    _draftRawEnd = null;
    _pointer = null;
    _draftFromAnchor = false;
    _pressPosition = null;
    try {
      // One FFI call for the completed gesture.
      if (_draftKind == VectorKind.stroke) {
        // The brush was heard while it travelled: nothing when it lifts.
        // A smoothed trait ends where the pointer is, not where its filter
        // was; then only the points that the eye can see are kept.
        final pressures = _drafting.pressures;
        if (seen != null &&
            (seen.x != points.last.x || seen.y != points.last.y)) {
          points.add(seen);
          pressures?.add(pressures.last);
        }
        _addTrait(points, pressures);
      } else if (_draftKind == VectorKind.stamp) {
        final box = _stampBox(points.first, points.last);
        final look = _drafting.stampLook;
        if (look.isPlain) {
          _document!.addStamp(
            box.first,
            box.second,
            stamp: _draftStamp,
            rgb: _draftColor,
          );
        } else {
          // Turned or mirrored before it is posed (Color 1.1).
          _document!.addObject(
            VectorKind.stamp,
            [box.first, box.second],
            rgb: _draftColor,
            width: 1,
            param: _draftStamp,
            look: look,
          );
        }
        _sound(StudioSound.stamp);
      } else {
        var makes = isUsableShape(_draftKind, points.first, points.last);
        if (fromAnchor) {
          // The second click of a shape made of two. Where it lands is told
          // on the screen, as the hand sees it, whatever the zoom.
          final end = rawEnd ?? points.last;
          final away =
              math.sqrt(
                math.pow(end.x - points.first.x, 2) +
                    math.pow(end.y - points.first.y, 2),
              ) *
              (_view?.scale ?? 1);
          if (away <= shapeMarkReach(touch: _pressByTouch)) {
            // On the little circle itself: the circle goes, nothing is
            // drawn. A double click leaves no speck on the sheet.
            _shapeAnchor = null;
            makes = false;
          } else if (makes) {
            _shapeAnchor = null;
          }
          // Elsewhere, where no shape can hold — level with the first click
          // for a rectangle or an oval — the circle keeps waiting.
        } else if (clicked && madeOfTwoClicks(_draftKind)) {
          // A click that did not move poses where the shape starts, and
          // draws nothing: a speck left by a trembling hand is not a shape.
          _shapeAnchor = ShapeAnchor(points.first, _draftKind);
          makes = false;
          _sound(StudioSound.click);
        }
        if (!makes) {
          if (mounted) {
            setState(() {
              _revision++;
            });
          }
          return;
        }
        if (_draftKind == VectorKind.contour) {
          // A shape of 1.1: its outline in the box of the two corners.
          _document!.addObject(
            VectorKind.contour,
            RustDocument.shapeOutline(
              _drafting.shape ?? _newShape,
              points.first,
              points.last,
            ),
            rgb: _draftColor,
            width: _draftWidth,
            fillRgb: _draftFillRgb,
          );
        } else {
          _document!.addShape(
            _draftKind,
            points.first,
            points.last,
            rgb: _draftColor,
            width: _draftWidth,
            fillRgb: _draftFillRgb,
          );
        }
        // A shape drawn by a drag was heard while it was drawn; one made of
        // two clicks is heard as it appears.
        if (!_shapeHeard) _sound(StudioSound.shape);
      }
      _refreshAfterMutation();
    } catch (error) {
      _error(error);
    }
    if (mounted) {
      setState(() {
        _revision++;
      });
    }
  }

  // A finished trait becomes what its tool makes of it: a trait painted as
  // a line, its marks (a tool of 1.1, a stylus), the same wherever a magic
  // repeats it, or, with the magnet, the shape it draws.
  void _addTrait(List<DocumentPoint> points, List<int>? pressures) {
    final document = _document!;
    final drawn = _drafting;
    if (_tool == StudioTool.magnet) {
      final shape = document.recogniseShape(points);
      if (shape != null) {
        _addMagnetShape(shape);
        return;
      }
    }
    final look = ObjectLook(tool: drawn.tool, seed: drawn.seed);
    // A trait painted as a line keeps the points the eye can see; marks
    // keep every point, so that the sheet shows what was drawn.
    final marked = drawn.tool.paintsMarks || pressures != null;
    final kept = marked ? points : _simplified(points);
    final pressed = pressures == null ? null : Uint8List.fromList(pressures);
    if (drawn.copies.isEmpty && look.isPlain && pressed == null) {
      document.addStroke(kept, rgb: _draftColor, width: _draftWidth);
      return;
    }
    document.addObjects([
      NewObject(
        VectorKind.stroke,
        kept,
        rgb: _draftColor,
        width: _draftWidth,
        look: look,
        pressures: pressed,
      ),
      for (final copy in drawn.copies)
        NewObject(
          VectorKind.stroke,
          [
            for (final p in kept)
              DocumentPoint(copy.x(p.x, p.y), copy.y(p.x, p.y)),
          ],
          rgb: _draftColor,
          width: _draftWidth,
          look: look,
          pressures: pressed,
        ),
    ]);
  }

  // The shape the magnet found, as the shape tools make it: filled when
  // they would be.
  void _addMagnetShape(RecognisedShape shape) {
    final document = _document!;
    final fill = _filled ? _fillColor : null;
    final points = shape.points;
    switch (shape.kind) {
      case VectorKind.line:
        document.addShape(
          VectorKind.line,
          points.first,
          points.last,
          rgb: _draftColor,
          width: _draftWidth,
        );
      case VectorKind.rectangle || VectorKind.ellipse:
        document.addObject(
          shape.kind,
          points,
          rgb: _draftColor,
          width: _draftWidth,
          fillRgb: fill,
          look: ObjectLook(rotation: normalAngle(shape.rotation)),
        );
      case VectorKind.contour:
        document.addObject(
          VectorKind.contour,
          points,
          rgb: _draftColor,
          width: _draftWidth,
          fillRgb: fill,
        );
      default:
        // A broken line: a trait of straight pieces.
        document.addStroke(points, rgb: _draftColor, width: _draftWidth);
    }
    _sound(StudioSound.shape);
  }

  /// The points of a trait without those that lie within a quarter of a
  /// pixel of the line through the others, on the screen as it is: fewer
  /// points to paint, to touch, to save and to replay, and the same trait.
  List<DocumentPoint> _simplified(List<DocumentPoint> points) {
    if (points.length <= 2) return points;
    final scale = _view?.scale ?? 1;
    final kept = simplifiedIndices(
      [for (final point in points) point.x],
      [for (final point in points) point.y],
      simplifyPixels / scale,
    );
    return kept.length == points.length
        ? points
        : [for (final index in kept) points[index]];
  }

  static const _stampDragPixels = 18.0;

  /// A real drag sizes the stamp; a click places it at the chosen size,
  /// centred on the pointer and moved just enough to stay on the sheet.
  @override
  ({DocumentPoint first, DocumentPoint second}) _stampBox(
    DocumentPoint start,
    DocumentPoint end,
  ) {
    final document = _document!;
    final smallest = stampSizeFor(
      ObjectSize.small,
      width: document.width,
      height: document.height,
    );
    final dragged = math.max((end.x - start.x).abs(), (end.y - start.y).abs());
    // A drag is told from a click on the screen, where the hand moves: a
    // click that trembles by a few pixels poses the chosen size, not a speck.
    // In the units of the sheet the same tremble can be a large distance.
    final draggedPixels = dragged * (_view?.scale ?? 1);
    if (draggedPixels >= _stampDragPixels &&
        dragged >= smallest / 4 &&
        isUsableShape(_draftKind, start, end)) {
      return (first: start, second: end);
    }
    final side = stampSizeFor(
      _stampSize,
      width: document.width,
      height: document.height,
    );
    final left = (start.x - side / 2).clamp(0.0, document.width - side);
    final top = (start.y - side / 2).clamp(0.0, document.height - side);
    return (
      first: DocumentPoint(left.toDouble(), top.toDouble()),
      second: DocumentPoint(left + side, top + side),
    );
  }

  static String get _allLayersHidden =>
      tr('Tous les calques sont cachés. Ouvre les calques pour en montrer un.');
  // The same in an interface that does not show the layers.
  static String get _allLayersHiddenElsewhere => tr(
    'Tous les calques de ce dessin sont cachés. Un adulte peut en montrer un dans l’interface complète (Options).',
  );

  @override
  void _cancelDraft() {
    _gesture.lift();
    _latch = null;
    _endViewGesture();
    _draft = [];
    _draftStroke = null;
    _draftRawEnd = null;
    _steady = null;
    _string = null;
    _draftSeen = null;
    _pointer = null;
    _shapeAnchor = null;
    _draftFromAnchor = false;
    _pressPosition = null;
    if (_erasing) _endRub();
    _textAnchor = null;
    _potHeld = false;
    _potAt = null;
    _selectionStart = null;
    _selectionDragBounds = null;
    _selectionOffset.value = Offset.zero;
    if (mounted) {
      setState(() {
        _revision++;
      });
    }
  }

  void _pointerUp(PointerUpEvent event, DocumentViewport viewport) {
    if (_fingerUp(event)) return;
    if (_panPointer == event.pointer) {
      _pointerMove(event, viewport);
      if (!_beginPanLatch()) _endViewGesture();
    }
    if (_pointer == event.pointer) {
      _pointerMove(event, viewport);
      _finishStroke(released: true);
    }
  }
}

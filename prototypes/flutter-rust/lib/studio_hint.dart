// SPDX-License-Identifier: MIT
// « La pointe » and what a press would do where the pointer is (Color 1.2),
// for every tool; that of the pot comes from studio_pot.dart. Nothing here
// changes the drawing nor builds the studio.
part of 'main.dart';

mixin _StudioHint
    on _StudioCore, _StudioView, _StudioDecor, _StudioTools, _StudioPot {
  // --- What this part asks of the others ---------------------------------

  /// Where a stamp pressed at [start] and released at [end] is posed.
  ({DocumentPoint first, DocumentPoint second}) _stampBox(
    DocumentPoint start,
    DocumentPoint end,
  );

  // -------------------------------------------------------------------------

  /// Where the pointer that the preview follows is, in the frame of the
  /// sheet: the mouse that hovers, the finger on the sheet, the pointer of
  /// the keyboard. Null when none is over the sheet.
  Offset? _hintAt;

  /// The pointer of the keyboard moved last: a mouse that leaves the sheet
  /// does not take its preview away.
  bool _hintByKey = false;

  /// The pointer of the tool in hand; null where the pointer of the system
  /// says more: the hand that moves the sheet, the pipette.
  ToolPointer? get _toolPointer =>
      _panning || _spaceHeld || _picking ? null : ToolPointer(_tool, _color);

  /// A real pointer is on the sheet: the preview follows it, and « la
  /// pointe » when it is a mouse.
  void _hintFollows(PointerEvent event) {
    _hintAt = event.localPosition;
    _hintByKey = false;
    _hintByFinger = event.kind == PointerDeviceKind.touch;
    if (event.kind == PointerDeviceKind.mouse) {
      _hint.mouseAt = event.localPosition;
    }
    _pointerOverDecor(
      event.localPosition,
      mouse: event.kind == PointerDeviceKind.mouse,
    );
  }

  /// A finger or a pen left the sheet: nothing is under it any more. A
  /// mouse stays where it is.
  void _hintLifted(PointerEvent event) {
    if (event.kind != PointerDeviceKind.mouse && !_hintByKey) _hintAt = null;
  }

  /// The mouse left the frame of the sheet.
  void _hintLeft() {
    if (!mounted) return;
    _hint.mouseAt = null;
    if (!_hintByKey && !_potHeld) _hintAt = null;
    _refreshHint();
  }

  /// Says again what the layer over the sheet shows: after every move of a
  /// pointer, and at every build of the sheet — the tool, the colour, a
  /// size or the view may have changed. It builds nothing.
  void _refreshHint() {
    if (!mounted) return;
    final viewport = _keyViewport;
    final pointer = _toolPointer;
    _hint
      ..pointer = pointer
      ..keyAt = _options.keyboardPointer || _options.switches != SwitchMode.off
          ? _keyPointerAt
          : null;
    final document = _document;
    if (_tool != StudioTool.fill) _dropPourHint();
    if (viewport == null ||
        document == null ||
        pointer == null ||
        _busy ||
        _confirmationOpen ||
        _viewMoving) {
      _dropPourHint();
      _hint.preview = null;
      return;
    }
    // The text waits for the pointer to be released: its stroke stays where
    // the press began.
    final anchor = _textAnchor;
    if (anchor != null) {
      _hint.preview = _caretAt(anchor);
      return;
    }
    final at = _hintAt;
    if (at == null) {
      _dropPourHint();
      _hint.preview = null;
      return;
    }
    final onSheet = viewport.contains(at.dx, at.dy);
    // Nothing is promised while a gesture goes on: what it makes is seen.
    final idle = _pointer == null && _latch == null && !_hintByFinger;
    switch (_tool) {
      case StudioTool.fill:
        if (onSheet && (idle || _potHeld)) {
          _pourHintAt(at, viewport.point(at.dx, at.dy), viewport.scale);
        } else {
          _dropPourHint();
          _hint.preview = null;
        }
      case StudioTool.eraser:
        _hint.preview = idle || _erasing
            ? EraserPreview(at: at, radius: _eraserPixels)
            : null;
      case StudioTool.select:
        _hint.preview = null;
      case StudioTool.text:
        _hint.preview = onSheet && idle
            ? _caretAt(viewport.point(at.dx, at.dy))
            : null;
      case StudioTool.stamp:
        _hint.preview = onSheet && idle
            ? _stampPreviewAt(viewport.point(at.dx, at.dy))
            : null;
      case StudioTool.brush ||
          StudioTool.magic ||
          StudioTool.magnet ||
          StudioTool.line ||
          StudioTool.rectangle ||
          StudioTool.ellipse ||
          StudioTool.shapes:
        // Between the two clicks of a shape, the shape itself is shown.
        _hint.preview = onSheet && idle && _shapeAnchor == null
            ? _dotAt(at)
            : null;
    }
  }

  // A dot of the size and colour of the trait the tool would begin.
  DotPreview _dotAt(Offset at) {
    final tool = _strokeTool;
    return DotPreview(
      at: at,
      width: _width,
      rgb: _color,
      square: tool == BrushTool.felt,
      opacity: tool == BrushTool.felt ? markerAlpha / 255 : 1,
      // The rainbow and the confetti have colours of their own.
      hollow: tool == BrushTool.rainbow || tool == BrushTool.confetti,
      copies: _tool == StudioTool.magic ? _copies : const [],
    );
  }

  /// The other places where the magic in hand draws the same trait.
  List<SymmetryCopy> get _copies => symmetryOf(
    _magic,
    _document!.width.toDouble(),
    _document!.height.toDouble(),
  );

  // The stroke where the first letter of a text begun at [anchor] would be
  // written, at the size chosen last: the top of its first line, kept on
  // the sheet as the text will be.
  CaretPreview _caretAt(DocumentPoint anchor) {
    final document = _document!;
    final height =
        textSizeFor(_textSize, width: document.width, height: document.height) *
        textFonts[_textFont].lineHeight;
    return CaretPreview(
      top: DocumentPoint(
        anchor.x,
        anchor.y.clamp(0.0, math.max(0.0, document.height - height)).toDouble(),
      ),
      height: height,
      rgb: _color,
    );
  }

  // The stamp a click at [point] would pose: the chosen one, at the chosen
  // size, turned and mirrored as chosen, where [_stampBox] puts it.
  PosedStampPreview? _stampPreviewAt(DocumentPoint point) {
    try {
      final box = _stampBox(point, point);
      return PosedStampPreview(
        RenderedElement(
          StrokeData(
            [box.first, box.second],
            _color,
            1,
            kind: VectorKind.stamp,
            stamp: _stampId,
            look: _stampLook,
          ),
        ),
      );
    } catch (_) {
      // A stamp that cannot be shown is still posed by the click.
      return null;
    }
  }
}

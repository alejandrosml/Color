// SPDX-License-Identifier: MIT
// The view of the sheet: the zoom, the two fingers that lead it, the
// trackpad, the wheel, and the hand that moves it. It never changes the
// drawing.
part of 'main.dart';

mixin _StudioView on _StudioCore {
  // --- What this part asks of the others ---------------------------------

  /// The shape that waits for its second click no longer follows the pointer.
  void _forgetAnchorEnd();

  // -------------------------------------------------------------------------

  // The view kept its size during a gesture although its room changed.
  bool _viewWaits = false;
  Offset? _panLast;
  double _trackpadScale = 1;
  // Where the hand began to move the sheet, and how far it went since.
  Offset? _panStart;

  // The simplest interface leaves the view alone: the sheet stays whole,
  // whatever the wheel, the trackpad or the keyboard ask.
  bool get _viewEnabled =>
      !_busy &&
      !_confirmationOpen &&
      _document != null &&
      _options.viewControls;

  void _changeView(ViewTransform view) {
    _view = view;
    // The shape that follows the pointer between two clicks was drawn for
    // the view of before: it comes back at the next move of the pointer.
    _forgetAnchorEnd();
    _viewRebuild.value++;
  }

  /// A gesture goes on on the sheet — a trait, an element or the view
  /// taken, by a pointer, fingers or a trackpad, with or without a held
  /// button. The decor of a universe then stops where it is, until the
  /// gesture ends: nothing must slow a trait down (Color 1.2).
  bool get _gestureOnSheet =>
      _pointer != null ||
      _panPointer != null ||
      _trackpadPointer != null ||
      _latch != null ||
      _pinching ||
      _fingers.isNotEmpty;

  /// The hand, two fingers or a trackpad are moving the view.
  bool get _viewMoving =>
      _pinching || _panPointer != null || _trackpadPointer != null;

  void _endViewGesture() {
    if (_latch == _Latch.pan) _latch = null;
    _panPointer = null;
    _panLast = null;
    _panStart = null;
    _trackpadPointer = null;
    _trackpadScale = 1;
    // The images followed the view: they are made again where it stopped.
    if (_paintedMoving) _viewRebuild.value++;
    // The room of the sheet changed while a pointer held the view: every
    // end of a gesture comes through here, and the next build fits it.
    if (_viewWaits && mounted) setState(() {});
  }

  void _zoom(double factor) {
    if (!_viewEnabled || _view == null) return;
    _finishStroke();
    _changeView(
      _view!.zoomAt(
        factor,
        anchorX: _view!.viewWidth / 2,
        anchorY: _view!.viewHeight / 2,
      ),
    );
  }

  void _fitView() {
    if (!_viewEnabled || _view == null) return;
    _finishStroke();
    _changeView(_view!.resetToFit());
  }

  void _pointerSignal(PointerSignalEvent event) {
    if (!_viewEnabled ||
        _view == null ||
        _pointer != null ||
        _panPointer != null ||
        _trackpadPointer != null ||
        event is! PointerScrollEvent) {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(event, (signal) {
      final scroll = signal as PointerScrollEvent;
      if (HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isMetaPressed) {
        _changeView(
          _view!.zoomAt(
            math.exp((-scroll.scrollDelta.dy * .002).clamp(-4, 4)),
            anchorX: scroll.localPosition.dx,
            anchorY: scroll.localPosition.dy,
          ),
        );
      } else {
        _changeView(
          _view!.panBy(-scroll.scrollDelta.dx, -scroll.scrollDelta.dy),
        );
      }
    });
  }

  // The fingers on the sheet. Two of them zoom and move the view, as on
  // any tablet: the trait the first one had begun is let go, and no finger
  // draws again before all of them have left the screen.
  final _fingers = <int, Offset>{};
  bool _pinching = false;
  double _pinchDistance = 0;
  Offset _pinchFocus = Offset.zero;

  bool _drawsOrHolds(int pointer) =>
      pointer == _pointer || pointer == _panPointer;

  void _startPinch() {
    final points = _fingers.values.take(2).toList();
    _pinchDistance = (points[0] - points[1]).distance;
    _pinchFocus = (points[0] + points[1]) / 2;
  }

  /// A finger that comes down. True when it is no business of the tools:
  /// a second finger, which zooms and moves the view with the first.
  bool _fingerDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch) return false;
    // A hand that rests while a pen draws: none of its fingers is heard,
    // and they make no gesture of two fingers (D-08).
    if (_pointer != null && _isPen(_drawingKind)) return true;
    _fingers[event.pointer] = event.localPosition;
    if (_fingers.length < 2 && !_pinching) return false;
    if (!_pinching && _viewEnabled && _view != null) {
      // What the first finger began is not kept: it was the start of a
      // gesture of two fingers.
      if (_pointer != null) _cancelDraft();
      _pinching = true;
    }
    if (_pinching && _fingers.length >= 2) _startPinch();
    return true;
  }

  bool _fingerMove(PointerMoveEvent event) {
    if (event.kind != PointerDeviceKind.touch ||
        !_fingers.containsKey(event.pointer)) {
      return false;
    }
    _fingers[event.pointer] = event.localPosition;
    // While a pen draws, the hand that rests is not heard (D-08).
    if (_pointer != null && _isPen(_drawingKind)) return true;
    // Without the view to move, the finger that draws goes on drawing and
    // the others are not heard.
    if (!_pinching) {
      return _fingers.length >= 2 && !_drawsOrHolds(event.pointer);
    }
    if (_fingers.length < 2 || _view == null || !_viewEnabled) return true;
    final points = _fingers.values.take(2).toList();
    final distance = (points[0] - points[1]).distance;
    final focus = (points[0] + points[1]) / 2;
    var view = _view!;
    if (_pinchDistance > 0 && distance > 0) {
      view = view.zoomAt(
        distance / _pinchDistance,
        anchorX: focus.dx,
        anchorY: focus.dy,
      );
    }
    final moved = focus - _pinchFocus;
    _changeView(view.panBy(moved.dx, moved.dy));
    _pinchDistance = distance;
    _pinchFocus = focus;
    return true;
  }

  /// A finger that leaves. True when it was one of a gesture of several.
  bool _fingerUp(PointerEvent event) {
    if (event.kind != PointerDeviceKind.touch ||
        !_fingers.containsKey(event.pointer)) {
      return false;
    }
    final several =
        _pinching || (_fingers.length >= 2 && !_drawsOrHolds(event.pointer));
    _fingers.remove(event.pointer);
    if (_fingers.isEmpty && _pinching) {
      _pinching = false;
      _endViewGesture();
    } else if (_pinching && _fingers.length >= 2) {
      _startPinch();
    }
    return several;
  }

  void _trackpadStart(PointerPanZoomStartEvent event) {
    if (!_viewEnabled ||
        _view == null ||
        _pointer != null ||
        _panPointer != null ||
        _trackpadPointer != null) {
      return;
    }
    _trackpadPointer = event.pointer;
    _trackpadScale = 1;
  }

  void _trackpadUpdate(PointerPanZoomUpdateEvent event) {
    if (_trackpadPointer != event.pointer || !_viewEnabled) return;
    var view = _view!;
    if (event.scale.isFinite && event.scale > 0) {
      final anchor = event.localPosition + event.pan - event.panDelta;
      view = view.zoomAt(
        event.scale / _trackpadScale,
        anchorX: anchor.dx,
        anchorY: anchor.dy,
      );
      _trackpadScale = event.scale;
    }
    _changeView(view.panBy(event.panDelta.dx, event.panDelta.dy));
  }
}

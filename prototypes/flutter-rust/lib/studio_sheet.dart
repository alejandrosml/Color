// SPDX-License-Identifier: MIT
// The sheet as a widget, between the pebbles: what hears the pointers, what
// paints the drawing, and what lies over it.
part of 'main.dart';

mixin _StudioSheet
    on
        _StudioCore,
        _StudioView,
        _StudioDecor,
        _StudioSelection,
        _StudioTools,
        _StudioPot,
        _StudioHint,
        _StudioGestures {
  /// The part of the studio that hears the pointer for the sheet, for the
  /// switches and a pointer at rest (studio_hands.dart).
  final _surfaceKey = GlobalKey();

  /// The stage of the sheet: where it is drawn and touched, in the studio
  /// of the pebbles [galets]. The decor and its names are laid behind and
  /// over it by the studio, on the whole window, and nothing is written
  /// around the sheet.
  Widget _canvas(GaletsLayout galets) => LayoutBuilder(
    builder: (context, constraints) {
      // The room that the pebbles keep around the sheet.
      final sheetPadding = galets.padding;
      // While a pointer is down the view keeps the size it had at the press.
      // A control that appears under the sheet, a sentence that wraps or a
      // window that is resized would otherwise slide the sheet under the
      // pointer, and the element or the trait with it. The view catches up
      // at the first build after the gesture.
      // The same between the two clicks of a shape: the little circle must
      // stay where the first click was, though the sentence of help changes.
      final held =
          _pointer != null ||
          _panPointer != null ||
          _trackpadPointer != null ||
          _shapeAnchor != null;
      if (_view == null) {
        _view = ViewTransform.fit(
          viewWidth: constraints.maxWidth,
          viewHeight: constraints.maxHeight,
          padding: sheetPadding,
          documentWidth: _document!.width.toDouble(),
          documentHeight: _document!.height.toDouble(),
        );
      } else if (!held) {
        _view = _view!.resize(
          viewWidth: constraints.maxWidth,
          viewHeight: constraints.maxHeight,
          padding: sheetPadding,
        );
        _viewWaits = false;
      } else if (_view!.viewWidth != constraints.maxWidth ||
          _view!.viewHeight != constraints.maxHeight) {
        // The end of the gesture asks for the build that catches up.
        _viewWaits = true;
      }
      return ValueListenableBuilder<int>(
        valueListenable: _viewRebuild,
        builder: (context, _, child) {
          final viewport = DocumentViewport.fromTransform(_view!);
          // What the pointer of the keyboard moves on (Color 1.1).
          _keyViewport = viewport;
          _keySheetSize = constraints.biggest;
          // The tool, the colour, a size or the view may have changed: the
          // pointer and the preview over the sheet follow (Color 1.2).
          _refreshHint();
          // The pebbles have the whole window behind the stage, and the
          // studio lays the decor there itself: nothing is painted under
          // the sheet here but its shadow.
          return Stack(
            children: [
              // Among the pebbles the sheet floats: its shadow, wherever
              // the view shows it.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: GaletSheetShadow(
                      Rect.fromLTWH(
                        viewport.left,
                        viewport.top,
                        viewport.width,
                        viewport.height,
                      ),
                      look: studioLook.value,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Semantics(
                  key: _surfaceKey,
                  label: forTouch(
                    trf(
                      'Feuille de dessin {0} par {1} unités. Souris ou stylet.',
                      [_document!.width, _document!.height],
                    ),
                  ),
                  child: _StageMouseRegion(
                    // The interface draws the pointer of the tool itself,
                    // « la pointe » (Color 1.2): the pointer of the
                    // system shows only where it says more — the hand
                    // that moves the sheet, the pipette, and beside the
                    // sheet over a decor.
                    held: _panning || _spaceHeld
                        ? SystemMouseCursors.grab
                        : _picking
                        ? SystemMouseCursors.precise
                        : null,
                    beside: _stageCursor,
                    onEnter: (event) {
                      _hintFollows(event);
                      _refreshHint();
                    },
                    onExit: (_) {
                      _forgetAnchorEnd();
                      // A gesture without a held button ends where the
                      // pointer leaves the frame of the sheet.
                      _endLatch();
                      _hintLeft();
                      _asking.lift();
                    },
                    child: Listener(
                      key: const Key('drawingSurface'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (raw) {
                        final event = _touchShifted(raw);
                        _decorDown(event);
                        if (!_fingerDown(event)) {
                          _hintFollows(event);
                          _pointerDown(event, viewport);
                        }
                        _refreshHint();
                      },
                      onPointerMove: (raw) {
                        final event = _touchShifted(raw);
                        _asking.move(event.localPosition + _stageOrigin);
                        if (!_fingerMove(event)) {
                          _hintFollows(event);
                          _pointerMove(event, viewport);
                        }
                        _refreshHint();
                      },
                      onPointerHover: (event) {
                        _hintFollows(event);
                        _pointerHover(event, viewport);
                        _refreshHint();
                      },
                      onPointerSignal: _pointerSignal,
                      onPointerPanZoomStart: _trackpadStart,
                      onPointerPanZoomUpdate: _trackpadUpdate,
                      onPointerPanZoomEnd: (event) {
                        if (_trackpadPointer == event.pointer) {
                          _endViewGesture();
                        }
                      },
                      onPointerUp: (raw) {
                        final event = _touchShifted(raw);
                        _asking.lift();
                        _liftedAt = raw.position;
                        final magicBefore = _tool == StudioTool.magic
                            ? _document?.undoCount
                            : null;
                        _pointerUp(event, viewport);
                        if (magicBefore != null &&
                            _document?.undoCount != magicBefore &&
                            softEffectsHere(context)) {
                          showSparkles(context, raw.position);
                        }
                        _hintLifted(event);
                        _refreshHint();
                      },
                      onPointerCancel: (event) {
                        _asking.lift();
                        _hintLifted(event);
                        if (!_fingerUp(event)) {
                          if (_panPointer == event.pointer) {
                            _endViewGesture();
                          }
                          if (_pointer == event.pointer) _cancelDraft();
                        }
                        _refreshHint();
                      },
                      // The picture of the sheet, as the reference
                      // images of test/reference_images_test.dart take it.
                      child: RepaintBoundary(
                        key: const Key('sheetPicture'),
                        child: CustomPaint(
                          painter: DocumentPainter(
                            viewport: viewport,
                            paperRgb: _document!.paperRgb,
                            background: _backgroundImage,
                            strokes: _strokes,
                            paintOrder: _document!.paintOrder,
                            draft: _drafting,
                            repaint: _canvasRepaint,
                            revision: _revision,
                            selectedIndex: _selectedIndex,
                            selectionBounds: _selectedPaintBounds,
                            selectionOffset: _selectionOffset,
                            // What is being drawn lies on the active layer,
                            // under the layers above it: on a colouring
                            // page, under the lines of the page, as it will
                            // once the pointer is released.
                            draftDepth: draftDepthOf(
                              strokes: _strokes,
                              paintOrder: _document!.paintOrder,
                              layers: _document!.layers,
                              activeLayer: _document!.activeLayer,
                            ),
                            anchor: _shapeAnchor,
                            anchorDrawn: _draftFromAnchor,
                            anchorRgb: _color,
                            anchorWidth: _width,
                            anchorFillRgb: _filled && _tool.drawsFillableShape
                                ? _fillColor
                                : null,
                            anchorShape: _newShape,
                            images: _sheetImages,
                            pixelRatio: MediaQuery.devicePixelRatioOf(context),
                            viewMoving: _paintedMoving = _viewMoving,
                            currentStrokes: () => _strokes,
                          ),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // « La pointe » of the tool, and what a press would do
              // where it is (Color 1.2): painted apart from the sheet,
              // which a pointer that moves never paints again.
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      key: const Key('sheetHint'),
                      painter: SheetHintPainter(
                        viewport: viewport,
                        hint: _hint,
                      ),
                    ),
                  ),
                ),
              ),
              // The pointer of the keyboard or the gamepad (Color 1.1).
              if (_keyPointerAt != null &&
                  (_options.keyboardPointer ||
                      _options.switches != SwitchMode.off))
                Positioned(
                  left: _keyPointerAt!.dx - 14,
                  top: _keyPointerAt!.dy - 14,
                  child: IgnorePointer(
                    child: CustomPaint(
                      key: const Key('keyPointer'),
                      size: const Size.square(28),
                      painter: KeyPointerPainter(pressed: _keyDown),
                    ),
                  ),
                ),
              // While the pot reads the drawing: nothing to see, it is quick;
              // the tests wait for it to go.
              if (_pouring)
                const Positioned(
                  left: 0,
                  top: 0,
                  child: SizedBox.shrink(key: Key('pouring')),
                ),
              if (_busyLabel != null)
                Positioned.fill(
                  child: Semantics(
                    liveRegion: true,
                    child: ColoredBox(
                      color: const Color(0xeafffefa),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(child: Text(_busyLabel!)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    },
  );
}

/// The frame of the sheet for a mouse: its pointer is [held] while the
/// studio holds one — the hand, the pipette — and otherwise the one of
/// [beside], which changes when the pointer goes from the sheet to the
/// decor beside it. Only this region is built again then, not what it
/// holds.
class _StageMouseRegion extends StatelessWidget {
  const _StageMouseRegion({
    required this.held,
    required this.beside,
    required this.onEnter,
    required this.onExit,
    required this.child,
  });
  final MouseCursor? held;
  final ValueListenable<MouseCursor> beside;
  final PointerEnterEventListener onEnter;
  final PointerExitEventListener onExit;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<MouseCursor>(
    valueListenable: beside,
    child: child,
    builder: (context, cursor, child) => MouseRegion(
      cursor: held ?? cursor,
      onEnter: onEnter,
      onExit: onExit,
      child: child,
    ),
  );
}

// SPDX-License-Identifier: MIT
// The chosen element: finding it under a finger, and what can be done with
// it — move, turn, mirror, copy, resize, recolour, send to another layer or
// take away. Each is one step for « Annuler ».
part of 'main.dart';

const _growFactor = 1.25;

const _shrinkFactor = 0.8;

String get _textTooLarge => tr(
  'Ce texte est trop grand pour la feuille. Choisis une taille plus petite ou un texte plus court.',
);

mixin _StudioSelection on _StudioCore, _StudioDecor {
  @override
  void dispose() {
    _selectionOffset.dispose();
    super.dispose();
  }

  int? _selectedIndex;
  DocumentPoint? _selectionStart;
  Rect? _selectionDragBounds;
  StrokeData? _selectionBoundsObject;
  Rect? _selectionPaintBounds;
  final _selectionOffset = ValueNotifier<Offset>(Offset.zero);

  StrokeData? get _selectedObject =>
      _selectedIndex == null ? null : _document!.strokes[_selectedIndex!];

  Rect _boundsForObject(int index, StrokeData object) {
    // Only this studio's concrete RustDocument snapshots use prepared bounds.
    // Rendered elements are retained only for the current document, and an
    // order/index mismatch must never reuse another object's observation.
    final objects = _document?.strokes;
    if (objects != null &&
        index >= 0 &&
        index < objects.length &&
        index < _strokes.length &&
        identical(objects[index], object) &&
        identical(_strokes[index].data, object)) {
      return _strokes[index].controlBounds;
    }
    return objectBounds(object);
  }

  Rect? get _selectedPaintBounds {
    final object = _selectedObject;
    if (!identical(object, _selectionBoundsObject)) {
      _selectionBoundsObject = object;
      _selectionPaintBounds = object == null
          ? null
          : shownBounds(
              object,
              includeStroke: true,
              points: _boundsForObject(_selectedIndex!, object),
            );
    }
    return _selectionPaintBounds;
  }

  bool get _canEditSelection =>
      !_busy &&
      !_confirmationOpen &&
      _pointer == null &&
      _selectedIndex != null;

  /// The kind of object that the colours and sizes shown now apply to: the
  /// chosen element, or what the current tool draws.
  VectorKind? get _styledKind => _choosing ? _selectedObject?.kind : _tool.kind;
  bool get _canFill => _styledKind?.canFill ?? false;

  /// A stamp painted in its own colours only: no colour can be given to it.
  bool _keepsOwnColours(StrokeData object) =>
      object.kind == VectorKind.stamp &&
      stampArtOf(object)?.takesColour == false;

  @override
  void _setSelection(int? index) {
    _selectedIndex = index;
    _selectionStart = null;
    _selectionDragBounds = null;
    _selectionOffset.value = Offset.zero;
    _colorTarget = PaintColorTarget.stroke;
    if (index != null) {
      final object = _document!.strokes[index];
      // The colour kept by a stamp that shows none of it is nobody's choice:
      // the current colours stay.
      if (!_keepsOwnColours(object)) {
        _color = object.rgb;
        _fillColor = object.fillRgb ?? object.rgb;
      }
      // A text's size and a stamp's constant are not outline widths.
      if (!object.kind.isBoxObject) {
        _width = object.width.clamp(2.0, 48.0).toDouble();
      }
      _filled = object.fillRgb != null;
    }
    _revision++;
  }

  // The chosen element is the same one, now at [index]: the colours and the
  // width shown stay the ones it has.
  void _reselect(int index) {
    _selectedIndex = index;
    _selectionStart = null;
    _selectionDragBounds = null;
    _selectionOffset.value = Offset.zero;
    _revision++;
  }

  void _finishSelectionDrag() {
    if (_selectionStart == null) return;
    final delta = _selectionOffset.value;
    _selectionStart = null;
    _selectionDragBounds = null;
    _selectionOffset.value = Offset.zero;
    _pointer = null;
    try {
      if (_selectedIndex != null &&
          delta != Offset.zero &&
          _document!.moveObject(
            _selectedIndex!,
            delta.dx,
            delta.dy,
            constrain: true,
          )) {
        _refreshAfterMutation();
      }
    } catch (error) {
      _error(error);
    }
    if (mounted) {
      setState(() {
        _revision++;
      });
    }
  }

  void _deleteSelection() {
    if (!_canEditSelection) return;
    try {
      if (_document!.removeObject(_selectedIndex!)) {
        setState(() {
          _setSelection(null);
          _refreshAfterMutation();
        });
      }
    } catch (error) {
      _error(error);
    }
    _focus.requestFocus();
  }

  void _nudgeSelection(Offset requested) {
    // Arrow shortcuts belong to the page. A focused control (for example the
    // width slider) must never move an object via a bubbling modified arrow.
    if (!_canEditSelection || !_focus.hasPrimaryFocus) return;
    final delta = clampBoundsMovement(
      _boundsForObject(_selectedIndex!, _selectedObject!),
      requested,
      pageWidth: _document!.width.toDouble(),
      pageHeight: _document!.height.toDouble(),
    );
    try {
      if (_document!.moveObject(
        _selectedIndex!,
        delta.dx,
        delta.dy,
        constrain: true,
      )) {
        setState(_refreshAfterMutation);
      }
    } catch (error) {
      _error(error);
    }
  }

  void _escape() {
    if (_busy || _confirmationOpen) return;
    // An open panel of the pebbles goes first.
    if (_galetPanel != null) {
      _closeGaletPanel();
      return;
    }
    if (_shownName.value != null) {
      _closeName();
      return;
    }
    if (_picking) {
      setState(() => _picking = false);
      return;
    }
    final wasDragging = _selectionStart != null;
    // The sheet held by the hand is a gesture too: Échap lets it go and
    // does nothing else.
    final hadGesture = _pointer != null || _panPointer != null;
    // The little circle of a shape begun with a click goes first.
    final hadAnchor = _shapeAnchor != null;
    _cancelDraft();
    if (wasDragging || hadGesture || hadAnchor) return;
    if (_selectedIndex != null) {
      setState(() => _setSelection(null));
    } else if (_bigSheet) {
      // Nothing else to stop: Échap brings the panels back.
      setState(() => _bigSheet = false);
    }
  }

  // Turns the chosen element about the centre of its box: one step to undo.
  void _turnSelection(double angle) {
    final index = _selectedIndex;
    if (index == null || !_canEditSelection) return;
    final object = _document!.strokes[index];
    _changeLook(index, object, object.look.turnedBy(angle));
  }

  // Shows the chosen element in a mirror, left and right swapped as the
  // sheet shows it: one step to undo.
  void _mirrorSelection() {
    final index = _selectedIndex;
    if (index == null || !_canEditSelection) return;
    final object = _document!.strokes[index];
    _changeLook(index, object, object.look.flippedLeftRight());
  }

  void _changeLook(int index, StrokeData object, ObjectLook look) {
    try {
      if (_document!.setObjectPaint(
        index,
        fillRgb: object.fillRgb,
        look: look,
      )) {
        setState(() {
          _refreshAfterMutation();
          _reselect(index);
        });
        _sound(StudioSound.select);
      }
    } catch (error) {
      _error(error, message: tr('Cet élément n’a pas pu être tourné.'));
    }
    _focus.requestFocus();
  }

  void _duplicateSelection() {
    if (!_canEditSelection) return;
    try {
      final bounds = _boundsForObject(_selectedIndex!, _selectedObject!);
      var delta = clampBoundsMovement(
        bounds,
        const Offset(24, 24),
        pageWidth: _document!.width.toDouble(),
        pageHeight: _document!.height.toDouble(),
      );
      if (delta == Offset.zero) {
        delta = clampBoundsMovement(
          bounds,
          const Offset(-24, -24),
          pageWidth: _document!.width.toDouble(),
          pageHeight: _document!.height.toDouble(),
        );
      }
      if (_document!.duplicateObject(
        _selectedIndex!,
        delta.dx,
        delta.dy,
        constrain: true,
      )) {
        setState(() {
          _refreshAfterMutation();
          _setSelection(_document!.count - 1);
        });
      }
    } catch (error) {
      _error(error);
    }
    _focus.requestFocus();
  }

  void _reorderSelection(int destination) {
    if (!_canEditSelection) return;
    try {
      if (_document!.reorderObject(_selectedIndex!, destination)) {
        setState(() {
          // Keep the same object selected.
          _selectedIndex = destination;
          _refreshAfterMutation();
        });
      }
    } catch (error) {
      _error(error);
    }
    _focus.requestFocus();
  }

  // Order shows only among the elements of one layer: « devant » and
  // « derrière » are offered when another element of the chosen one's layer
  // lies on that side of it, and not for a change nobody could see.
  bool _hasLayerMate({required bool inFront}) {
    final strokes = _document!.strokes;
    final index = _selectedIndex!;
    final layer = strokes[index].layer;
    final candidates = inFront ? strokes.skip(index + 1) : strokes.take(index);
    return candidates.any((other) => other.layer == layer);
  }

  bool get _canBringForward =>
      _canEditSelection && _hasLayerMate(inFront: true);
  bool get _canSendBackward =>
      _canEditSelection && _hasLayerMate(inFront: false);

  /// Gives the chosen element a colour, a width or an inside at once: one
  /// step for Annuler, and nothing when it already has them. What is not
  /// named stays as the element has it. The element stays chosen.
  ///
  /// False when the element cannot be changed at this moment — a gesture
  /// holds it, a dialog is open — or when the core refuses: the caller then
  /// leaves the palette and the slider as the element is.
  bool _styleSelection({
    int? rgb,
    double? width,
    bool changeFill = false,
    int? fillRgb,
  }) {
    if (!_canEditSelection) return false;
    final object = _selectedObject!;
    final newRgb = rgb ?? object.rgb;
    final newWidth = width ?? object.width;
    final newFill = changeFill ? fillRgb : object.fillRgb;
    if (newRgb == object.rgb &&
        newWidth == object.width &&
        newFill == object.fillRgb) {
      return true;
    }
    try {
      if (_document!.setObjectStyle(
        _selectedIndex!,
        rgb: newRgb,
        width: newWidth,
        fillRgb: newFill,
      )) {
        _refreshAfterMutation();
      }
      return true;
    } catch (error) {
      _error(error);
      return false;
    }
  }

  // The topmost visible element under the pointer among those of [order],
  // bottom first. By default as « Choisir » and the eraser see it: what the
  // child can change, never the locked page of a colouring page, through
  // which the pointer reaches what lies under it.
  int? _objectAt(
    DocumentPoint point,
    double scale, {
    double tolerancePixels = 7,
    bool insideShapes = false,
    bool inkOnly = false,
    List<int>? order,
  }) => hitTestObjects(
    _document!.strokes,
    point,
    scale: scale,
    tolerancePixels: tolerancePixels,
    preparedBounds: _boundsForObject,
    paintOrder: order ?? _document!.unlockedPaintOrder,
    insideShapes: insideShapes,
    inkOnly: inkOnly,
  );
  // Below these sizes an element is hard to see and to catch again.
  static const _smallestExtent = 12.0;
  static const _smallestText = 12.0;

  /// Whether « Plus grand » (a factor above one) or « Plus petit » still has
  /// room: the element must fit the sheet and stay easy to catch.
  bool _canResizeSelection(double factor) {
    if (!_canEditSelection) return false;
    final document = _document!;
    final object = _selectedObject!;
    final bounds = _boundsForObject(_selectedIndex!, object);
    final isText = object.kind == VectorKind.text;
    if (bounds.longestSide == 0) {
      // A single dot has no size of its own: its width is its size.
      return factor > 1 ? object.width < 48 : object.width > 2;
    }
    if (factor > 1) {
      return bounds.width * factor <= document.width &&
          bounds.height * factor <= document.height &&
          (!isText || object.width * factor <= maxTextSize);
    }
    return isText
        ? object.width * factor >= _smallestText
        : bounds.longestSide * factor >= _smallestExtent;
  }

  /// One notch larger or smaller, around the element's centre: one step for
  /// Annuler. Outlines follow the size inside the range of the width slider.
  void _resizeSelection(double factor) {
    if (!_canResizeSelection(factor)) return;
    final document = _document!;
    final index = _selectedIndex!;
    final object = _selectedObject!;
    try {
      final bool changed;
      if (object.kind == VectorKind.text) {
        // A text is measured again at its new size: its box follows its words.
        final size = (object.width * factor)
            .clamp(minTextSize, maxTextSize)
            .toDouble();
        final layout = TextLayout(object.text!, size: size, rgb: object.rgb);
        final center = _boundsForObject(index, object).center;
        final box = textBoxAt(
          DocumentPoint(
            center.dx - layout.width / 2,
            center.dy - layout.height / 2,
          ),
          layout,
          pageWidth: document.width.toDouble(),
          pageHeight: document.height.toDouble(),
        );
        if (box == null) {
          _showProblem(StudioProblem.notice(_textTooLarge));
          return;
        }
        changed = document.setText(
          index,
          box.first,
          box.second,
          text: object.text!,
          rgb: object.rgb,
          size: size,
        );
      } else {
        final width = object.kind == VectorKind.stamp
            ? object.width
            : (object.width * factor)
                  .clamp(
                    math.min(object.width, 2.0),
                    math.max(object.width, 48.0),
                  )
                  .toDouble();
        changed = document.scaleObject(index, factor, width: width);
      }
      setState(() {
        if (changed) _refreshAfterMutation();
        // The slider follows the outline of the resized element.
        final resized = _selectedObject!;
        if (!resized.kind.isBoxObject) {
          _width = resized.width.clamp(2.0, 48.0).toDouble();
        }
      });
    } on RustCoreException {
      _showProblem(
        StudioProblem.notice(
          factor > 1
              ? tr('Cet élément ne peut pas être plus grand sur cette feuille.')
              : tr('Cet élément ne peut pas être plus petit.'),
        ),
      );
    } catch (error) {
      _error(error);
    }
    _focus.requestFocus();
  }

  /// The position of the layer to which « Ordre » sends the chosen object:
  /// the one just above (+1) or below (-1) its own. Null when there is none,
  /// or when it is a locked layer of a colouring page: nothing joins the
  /// page, and nothing passes it, so that the drawing of the child stays
  /// above the zones of the page and under its lines.
  int? _selectionLayerTarget(int direction) {
    final layers = _document!.layers;
    final position = layers.indexWhere(
      (layer) => layer.id == _selectedObject!.layer,
    );
    if (position < 0) return null;
    final target = position + direction;
    if (target < 0 || target >= layers.length || layers[target].locked) {
      return null;
    }
    return target;
  }

  /// Sends the chosen object to the layer above (+1) or below (-1) its own.
  void _moveSelectionLayer(int direction) {
    if (!_canEditSelection || !_options.layers) return;
    final document = _document!;
    final layers = document.layers;
    final target = _selectionLayerTarget(direction);
    if (target == null) return;
    final before = document.undoCount;
    var moved = false;
    try {
      // An object never disappears into a hidden layer.
      if (!layers[target].visible) document.setLayerVisible(target, true);
      moved = document.setObjectLayer(_selectedIndex!, layers[target].id);
    } catch (error) {
      _error(error);
    }
    setState(() {
      _refreshAfterEdits(before);
      // The object is now the last one, in front of its new layer.
      if (moved) _reselect(document.count - 1);
    });
    _focus.requestFocus();
  }

  bool _canMoveSelectionLayer(int direction) =>
      _canEditSelection &&
      _options.layers &&
      _selectionLayerTarget(direction) != null;
}

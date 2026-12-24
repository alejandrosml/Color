// SPDX-License-Identifier: MIT
// The tools: which one is in hand, its choices, the sentence that explains
// it; the colours and the pipette; the eraser.
part of 'main.dart';

mixin _StudioTools on _StudioCore, _StudioSelection {
  // --- What this part asks of the others ---------------------------------

  /// Another tool is in hand: what the last one kept may go.
  void _toolChanged(StudioTool tool);

  // -------------------------------------------------------------------------

  // The pointer is down with the eraser (Color 1.3): it erases where it
  // passes, whatever is painted there, on every layer in its reach.
  bool _erasing = false;
  // Where the eraser was at its previous sample, in the canvas's own units.
  Offset? _eraserLast;
  // Whether this gesture already made its one step for Annuler.
  bool _eraserCommitted = false;
  // Passes of the eraser that changed the sheet without building the
  // studio (Color 1.4): the end of the gesture builds it once.
  bool _rubbedQuietly = false;
  // The size of the eraser, of three (Color 1.3).
  ObjectSize _eraserSize = ObjectSize.medium;

  double get _eraserPixels => eraserPixels(_eraserSize);
  // Where the pointer went down with the text tool; the dialog opens on release.
  DocumentPoint? _textAnchor;
  ObjectSize _textSize = ObjectSize.medium;

  /// The letters of the next text: those chosen last (one of textFonts).
  int _textFont = 0;
  ObjectSize _stampSize = ObjectSize.medium;
  int _stampId = 0;

  /// The theme of stamps last opened; null before.
  StampTheme? _stampTheme;
  int get _draftStamp => _drafting.stamp;
  set _draftStamp(int stamp) => _drafting.stamp = stamp;
  // What the brush draws with, the magic of « Magie », the shape of
  // « Formes » (Color 1.1).
  BrushTool _brushTool = BrushTool.round;
  Magic _magic = Magic.rainbow;
  NewShape _newShape = NewShape.star;

  /// What « Formes » gives when it is chosen again: the shape tool used last.
  StudioTool _lastShapeTool = StudioTool.rectangle;

  /// How the next stamp is turned (an eighth of a turn at a time) and
  /// mirrored.
  int _stampEighths = 0;
  bool _stampMirrored = false;

  ObjectLook get _stampLook => ObjectLook(
    rotation: normalAngle(_stampEighths * math.pi / 4),
    mirrorX: _stampMirrored,
  );
  int _previousColor = 0xffffff;

  /// What a trait of the current tool is drawn with.
  BrushTool get _strokeTool => switch (_tool) {
    StudioTool.brush => _brushTool,
    StudioTool.magic => switch (_magic) {
      Magic.rainbow => BrushTool.rainbow,
      Magic.grass => BrushTool.grass,
      Magic.bricks => BrushTool.bricks,
      Magic.confetti => BrushTool.confetti,
      Magic.mirror || Magic.rosette || Magic.swirl => BrushTool.round,
    },
    _ => BrushTool.round,
  };

  int? get _draftFillRgb => _drafting.fillRgb;
  set _draftFillRgb(int? rgb) => _drafting.fillRgb = rgb;
  int get _draftColor => _drafting.rgb;

  /// The eraser (Color 1.3): it erases where it passes, as a real eraser
  /// does — a trait is bitten, not cut through; a filled shape, a text, a
  /// stamp, a zone of the paint pot keep the rest of themselves. Each element
  /// it touches keeps a hole there, that moves, grows and turns with it; what
  /// lay under it shows through, down to the paper or the photograph. The
  /// layers that are locked or hidden, the page of a colouring page, the
  /// photograph itself are out of its reach. One gesture is one step for
  /// Annuler; at its end, what it erased all over leaves the drawing.
  void _rub(List<DocumentPoint> path, double scale) {
    final document = _document;
    if (document == null || path.isEmpty) return;
    final radius = _eraserPixels / scale;
    final targets = eraserReach(
      document.strokes,
      path,
      radius: radius,
      paintOrder: document.unlockedPaintOrder,
      preparedBounds: _boundsForObject,
    );
    if (targets.isEmpty) return;
    try {
      final before = document.undoCount;
      final changed = document.rub(
        path,
        radius,
        targets: targets,
        merge: _eraserCommitted,
      );
      if (changed > 0) {
        _eraserCommitted = true;
        // After the first call of a gesture, the core joins the others to
        // its step: one Annuler takes the whole gesture back.
        final change = document.undoCount == before
            ? _HistoryChange.amend
            : _HistoryChange.edit;
        final rubbed = Rect.fromLTRB(
          path.map((point) => point.x).reduce(math.min),
          path.map((point) => point.y).reduce(math.min),
          path.map((point) => point.x).reduce(math.max),
          path.map((point) => point.y).reduce(math.max),
        ).inflate(radius);
        if (change == _HistoryChange.amend) {
          // The rest of the gesture changes the sheet alone (Color 1.4):
          // it is painted again where the eraser passed, and the studio is
          // built again once, at the end of the gesture (_endRub).
          _refreshAfterMutation(change: change, rubbed: rubbed);
          _rubbedQuietly = true;
          _canvasRepaint.value++;
        } else {
          setState(() => _refreshAfterMutation(change: change, rubbed: rubbed));
        }
      }
    } catch (error) {
      _error(error);
    }
  }

  /// The end of a gesture of the eraser: what it erased all over leaves the
  /// drawing, in the same step for Annuler.
  void _endRub() {
    final document = _document;
    final committed = _eraserCommitted;
    final quiet = _rubbedQuietly;
    _gesture.lift();
    _erasing = false;
    _eraserLast = null;
    _eraserCommitted = false;
    _rubbedQuietly = false;
    if (committed) {
      _sheetImages.rested();
      _canvasRepaint.value++;
    }
    try {
      if (document != null && committed && document.endRub() > 0 && mounted) {
        setState(() => _refreshAfterMutation(change: _HistoryChange.amend));
      } else if (quiet && mounted) {
        // What the passes changed without building the studio: all of it
        // shows what the drawing now is.
        setState(() {});
      }
    } catch (error) {
      _error(error);
    }
  }

  void _togglePicking() {
    if (_busy || _confirmationOpen) return;
    // The pipette is one more way to choose a colour between the two clicks
    // of a shape: like a colour of the palette, it leaves the first click
    // waiting.
    _settleLatch();
    final waiting = _pointer == null ? _shapeAnchor : null;
    _cancelDraft();
    setState(() {
      _picking = !_picking;
      if (waiting != null) {
        _shapeAnchor = waiting
          ..end = null
          ..rawEnd = null;
      }
    });
    _focus.requestFocus();
  }

  static String get _nothingToPick =>
      tr('Clique sur un élément de ton dessin pour reprendre sa couleur.');

  /// The pipette reads the colour under the pointer and chooses it, exactly
  /// as a click in the palette would: a chosen element takes it at once.
  /// The element that lends its colour is never changed, and may be one of
  /// the page of a colouring page.
  void _pickColorAt(DocumentPoint point, double scale) {
    final document = _document!;
    // Only ink, under the pointer: the colour taken is the one seen there,
    // the page's too.
    final index = _objectAt(
      point,
      scale,
      tolerancePixels: precisePixels,
      inkOnly: true,
      order: document.paintOrder,
    );
    if (index == null && _backgroundImage != null) {
      // The pixels of a background image are not read: drawn elements answer.
      _showProblem(StudioProblem.notice(forTouch(_nothingToPick)));
      return;
    }
    final chosen = _selectedObject;
    if (index == null && chosen != null && !_keepsOwnColours(chosen)) {
      // A chosen element takes the picked colour at once: a click that
      // misses every element must not turn it the colour of the paper.
      _showProblem(StudioProblem.notice(forTouch(_nothingToPick)));
      return;
    }
    final rgb = index == null
        ? document.paperRgb
        : colourOfObjectAt(document.strokes[index], point, scale: scale);
    _recentColors.remember(rgb);
    setState(() {
      _picking = false;
      _chooseColor(rgb);
    });
    _sound(StudioSound.colour);
  }

  // Where a chosen colour goes: the inside of shapes when that target is
  // selected, the main colour otherwise. A chosen element takes it at once.
  void _chooseColor(int rgb) {
    final chosen = _selectedObject;
    if (_canFill && _colorTarget == PaintColorTarget.fill) {
      if (chosen != null && !_styleSelection(changeFill: true, fillRgb: rgb)) {
        return;
      }
      _fillColor = rgb;
      _filled = true;
    } else {
      // A stamp that keeps its own colours has nothing to take: the colour
      // is then a choice for what comes next.
      if (chosen != null &&
          !_keepsOwnColours(chosen) &&
          !_styleSelection(rgb: rgb)) {
        return;
      }
      if (rgb != _color) _previousColor = _color;
      _color = rgb;
    }
  }

  /// A new sheet on which the colour in hand could not be seen — a blue as
  /// dark as a black paper, white on white — puts one that shows in hand.
  @override
  void _seenOnPaper() {
    Color of(int rgb) => Color(0xff000000 | rgb);
    final paper = of(_document!.paperRgb);
    double seen(int rgb) => StudioLook.contrast(of(rgb), paper);
    if (seen(_color) >= 1.6) return;
    final shown = [
      for (final colour in galetColours)
        if (seen(colour.rgb) >= 3) colour.rgb,
    ];
    if (shown.isEmpty) return;
    setState(() => _chooseColor(shown.last));
  }

  /// Whether the choices of the tool stand where its help would: for the
  /// tools of 1.1 that have some.
  bool get _hasVariants => ToolVariants.offers(_tool);

  /// Whether what the help says now matters more than the choices of the
  /// tool: the pipette, a latch, the sheet held.
  bool get _helpIsUrgent => _picking || _latch != null || _panning;

  String get _toolHelp => forTouch(_mouseToolHelp);

  String get _mouseToolHelp => _picking
      ? tr(
          'Clique sur une couleur de ton dessin pour la reprendre. Échap garde ta couleur.',
        )
      : _latch == _Latch.stroke
      ? tr(
          'Bouge pour dessiner. Clique pour arrêter ton trait. Échap l’enlève.',
        )
      : _latch == _Latch.move
      ? tr('Bouge pour déplacer l’élément. Clique pour le poser.')
      : _latch == _Latch.pan
      ? tr('Bouge pour déplacer la feuille. Clique pour la lâcher.')
      : _panning
      ? (_options.clicksHold
            ? tr(
                'Clique pour prendre la feuille, bouge, puis clique pour la lâcher. Les boutons + et − rapprochent ou éloignent ton dessin.',
              )
            : tr(
                'Glisse pour déplacer la feuille. Les boutons + et − rapprochent ou éloignent ton dessin.',
              ))
      : _shapeAnchor != null
      ? switch (_shapeAnchor!.kind) {
          VectorKind.line => tr(
            'Clique maintenant là où ta ligne doit s’arrêter. Échap enlève le petit cercle.',
          ),
          VectorKind.rectangle => tr(
            'Clique maintenant sur le coin d’en face de ton rectangle. Échap enlève le petit cercle.',
          ),
          VectorKind.ellipse => tr(
            'Clique maintenant plus loin, en biais : ton ovale se placera entre tes deux clics. Échap enlève le petit cercle.',
          ),
          // The shapes of 1.1, drawn in a box like a rectangle.
          _ => tr(
            'Clique maintenant plus loin, en biais : ta forme se placera entre tes deux clics. Échap enlève le petit cercle.',
          ),
        }
      : _holdFreeHelp ?? _tool.help;

  // What « dessiner sans tenir le bouton » changes in the sentence of a tool.
  String? get _holdFreeHelp => !_options.clicksHold
      ? null
      : switch (_tool) {
          StudioTool.brush => tr(
            'Clique pour commencer ton trait, bouge, puis clique pour l’arrêter. Tu peux aussi glisser.',
          ),
          StudioTool.select => tr(
            'Clique sur un élément pour le choisir. Clique encore dessus pour le prendre, bouge, puis clique pour le poser.',
          ),
          _ => null,
        };

  /// A finger's event where « Régler le toucher » says the finger meant to
  /// touch; any other pointer as it is.
  T _touchShifted<T extends PointerEvent>(T event) {
    final options = _options;
    if (event.kind != PointerDeviceKind.touch ||
        (options.touchShiftX == 0 && options.touchShiftY == 0)) {
      return event;
    }
    final shift = Matrix4.translationValues(
      options.touchShiftX,
      options.touchShiftY,
      0,
    );
    final transform = event.transform;
    if (transform != null) shift.multiply(transform);
    return event.transformed(shift) as T;
  }

  /// The tool a button of the bar gives: the one of its tools chosen last,
  /// the first at the start; the tool in hand when it is already its own.
  StudioTool _toolOfGroup(ToolGroup group) => _tool.group == group
      ? _tool
      : group == ToolGroup.shapes
      ? _lastShapeTool
      : group.tools.first;

  void _selectGroup(ToolGroup group) => _selectTool(_toolOfGroup(group));

  void _selectTool(StudioTool tool) {
    if (_busy || _confirmationOpen) return;
    if (tool.group == ToolGroup.shapes) _lastShapeTool = tool;
    if (tool != _tool) speak(tool.tip.$2);
    _settleLatch();
    _cancelDraft();
    setState(() {
      _setSelection(null);
      _tool = tool;
      _panning = false;
      _picking = false;
      _colorTarget = PaintColorTarget.stroke;
    });
    _toolChanged(tool);
    _sound(StudioSound.tool);
    _focus.requestFocus();
  }

  // Native menu commands can edit the document while the order popup is
  // open: resolve the intent against the current object count.
  void _orderSelection(SelectionOrder order) => switch (order) {
    SelectionOrder.front => _reorderSelection(_document!.count - 1),
    SelectionOrder.back => _reorderSelection(0),
    SelectionOrder.layerUp => _moveSelectionLayer(1),
    SelectionOrder.layerDown => _moveSelectionLayer(-1),
  };

  void _setFilled(bool value) => setState(() {
    // The chosen shape gains or loses its inside at once.
    if (_selectedObject != null &&
        !_styleSelection(
          changeFill: true,
          fillRgb: value ? _fillColor : null,
        )) {
      return;
    }
    _filled = value;
  });

  void _colorDialogChanged(bool open) {
    if (open) _finishStroke();
    if (mounted) setState(() => _confirmationOpen = open);
  }

  StampArt? get _currentStamp {
    try {
      return StampCatalog.instance[_stampId];
    } catch (_) {
      // The catalogue comes from the core; the studio stays usable without it.
      return null;
    }
  }
}

// SPDX-License-Identifier: MIT
// The studio and its pebbles (cut out of main.dart in Color 1.5, line for
// line): the lines of « galets » around the sheet, the rails of a telephone,
// and the panels that they open. They show the state of the studio and call
// its commands; they keep none of their own.
part of 'main.dart';

class _DrawingStudioState extends _StudioCore {
  /// « Mélanger » : the dialog where a colour is found or mixed, for the
  /// older children (the setting of the adults).
  Future<void> _mixGaletColour() async {
    if (_busy || _confirmationOpen || !_dialogAllowed) return;
    _settleLatch();
    _colorDialogChanged(true);
    int? chosen;
    try {
      chosen = await showPaintColorDialog(
        context,
        initialRgb: _galetColour,
        recentColors: _recentColors.colors,
      );
    } finally {
      _colorDialogChanged(false);
    }
    if (chosen != null && mounted) _pickGaletColour(chosen);
  }

  /// What the size button sizes: nothing (null), the width of a trait, or
  /// one of the three sizes of a text, of a stamp or of the eraser (Color
  /// 1.3).
  ({bool placed, bool forStamp, bool forEraser})? get _galetSized {
    if (_tool == StudioTool.fill) return null;
    if (_tool == StudioTool.eraser) {
      return (placed: true, forStamp: false, forEraser: true);
    }
    final kind = _styledKind;
    if (kind == VectorKind.text || kind == VectorKind.stamp) {
      // A chosen text changes size with its words (Modifier); a chosen
      // stamp keeps the size it was given.
      if (_choosing) return null;
      return (
        placed: true,
        forStamp: kind == VectorKind.stamp,
        forEraser: false,
      );
    }
    if (_choosing && (_selectedObject == null || kind!.isBoxObject)) {
      return null;
    }
    return (placed: false, forStamp: false, forEraser: false);
  }

  /// The width the size button shows: that of the chosen element, or the
  /// one in hand.
  double get _galetWidth =>
      _selectedObject != null && _choosing ? _selectedObject!.width : _width;

  void _pickGaletWidth(double width) {
    if (_busy || _confirmationOpen) return;
    setState(() {
      _galetPanel = null;
      // The chosen element takes it at once: one step for Annuler.
      if (_selectedObject != null && !_styleSelection(width: width)) return;
      _width = width;
    });
    _sound(StudioSound.tool);
    _focus.requestFocus();
  }

  /// Whether « lequel » has something to offer: the choices of the tool,
  /// or the inside of a shape.
  bool get _galetWhichOffered =>
      (!_choosing && _hasVariants) ||
      (_canFill && (!_choosing || _selectedObject != null));

  String get _galetWhichName => switch (_tool) {
    StudioTool.brush => tr('Sorte de trait'),
    StudioTool.magic => tr('Sorte de magie'),
    StudioTool.fill => tr('Façon de remplir'),
    StudioTool.stamp => trf('Tampon {0} · choisir un autre tampon', [
      _ownStamps.numbered(_stampId)?.name.toString() ??
          _currentStamp?.label ??
          '',
    ]),
    StudioTool.select => tr('Remplir la forme'),
    _ when _tool.group == ToolGroup.shapes => tr('Sorte de forme'),
    _ => tr('Rien à choisir pour cet outil'),
  };

  String get _galetWhichTitle => switch (_tool) {
    StudioTool.stamp => tr('Choisis un tampon'),
    _ => _galetWhichName,
  };

  // The widths of what the pebbles hold, as their buttons are laid out
  // below: the studio chooses what is written from what fits.
  static const _galetGap = 2.0;
  static double _galetWide(List<double> cells, {double padding = 12}) =>
      padding +
      cells.fold(0.0, (sum, cell) => sum + cell) +
      _galetGap * math.max(0, cells.length - 1);

  /// What a line holds in a room [across] wide. The tool in hand loses its
  /// name first; then white goes to the family of black, then brown to that
  /// of orange (the owner, 12 November 2026); what still does not hold is
  /// drawn a little smaller. [tools] and [colours]: the two halves of the
  /// line, which a window taller than wide lays one above the other.
  _GaletLinePlan _galetLinePlan(
    BuildContext context,
    double across, {
    bool tools = true,
    bool colours = true,
    bool shortest = false,
  }) {
    final groups = _options.groups;
    final simple = _options.simpleControls;
    final current = _galetColour;
    double textOf(String text, double size) => galetTextWidth(
      context,
      text,
      galetText(size, bold: true, color: studioGreen),
    );
    _GaletLinePlan plan({
      required bool named,
      required int places,
      required double cell,
    }) {
      final large = cell > GaletsLayout.cell;
      final size = large ? 18.0 : 16.0;
      final name = textOf(_tool.group.label, size);
      final longest = groups
          .map((group) => textOf(group.label, size))
          .fold(0.0, math.max);
      final palette = GaletPalette(places);
      final extra = !shortest && palette.swatchOf(current) == null;
      final lead = large ? 86.0 : 70.0;
      final widths = <double>[
        if (tools) ...[
          for (var index = 1; index < groups.length; index++) cell,
          if (named) ...[lead + name, longest - name] else cell,
          GaletRule.width,
          if (simple) ...[cell, cell, cell] else 52,
          66,
        ],
        if (tools && colours) GaletRule.width,
        if (colours) ...[
          for (var index = 0; index < palette.shown.length; index++) cell,
          if (extra) cell,
          if (_options.everyColour) cell,
        ],
      ];
      return _GaletLinePlan(
        named: named,
        palette: palette,
        cell: cell,
        // Its ends not counted: they give a little of their room before
        // anything else does.
        inner: widths.fold(0.0, (sum, each) => sum + each) + widths.length - 1,
        nameWidth: name,
        longest: longest,
        extra: extra,
      );
    }

    if (shortest) {
      // Eight colours; seven and the button of every colour where an
      // adult asked for it: the same width, and the same windows.
      return plan(
        named: false,
        places: _options.everyColour ? 7 : 8,
        cell: GaletsLayout.cell,
      );
    }
    final candidates = [
      if (simple) ...[
        plan(named: true, places: 10, cell: GaletsLayout.largeCell),
        plan(named: false, places: 10, cell: GaletsLayout.largeCell),
      ],
      if (tools) plan(named: true, places: 10, cell: GaletsLayout.cell),
      plan(named: false, places: 10, cell: GaletsLayout.cell),
      if (colours)
        for (var places = 9; places >= GaletPalette.fewest; places--)
          plan(named: false, places: places, cell: GaletsLayout.cell),
    ];
    for (final candidate in candidates) {
      // A name is written only where the line keeps its full ends.
      if (candidate.inner + (candidate.named ? 20 : 8) <= across) {
        return candidate;
      }
    }
    return candidates.last;
  }

  @override
  Widget _galetsBody(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final document = _document!;
    final across = window.width - 2 * GaletsLayout.side;
    final form = GaletsLayout.formFor(
      window: window,
      safe: safe,
      phone: _phoneLayout(context),
      lineMin:
          _galetLinePlan(context, across, shortest: true).inner +
          8 +
          2 * GaletsLayout.side,
      documentWidth: document.width.toDouble(),
      documentHeight: document.height.toDouble(),
    );
    _galetsForm = form;
    // A panel belongs to the form that opened it: a window that changes
    // form puts it away.
    final ofRails =
        _galetPanel == _GaletPanel.drawer || _galetPanel == _GaletPanel.colours;
    final ofLines =
        _galetPanel == _GaletPanel.drawing ||
        _galetPanel == _GaletPanel.size ||
        _galetPanel == _GaletPanel.which;
    if (form == GaletsForm.rails ? ofLines : ofRails) _galetPanel = null;
    if (form == GaletsForm.rails) return _galetsRails(context, window, safe);

    final two = form == GaletsForm.two;
    final linePlan = _galetLinePlan(context, across, colours: !two);
    final coloursPlan = two
        ? _galetLinePlan(context, across, tools: false)
        : linePlan;
    _galetPalette = coloursPlan.palette;
    final lineHigh = linePlan.cell + 16;
    // A decor stands around the sheet of a wide window on a computer; none
    // on a tablet (the owner, 12 November 2026), and none around two
    // lines, which leave it no ground to stand on.
    final worn = touchFirst || two ? null : _universe.decor;
    GaletsLayout laid({required bool decor, bool? big}) => GaletsLayout(
      form: form,
      window: window,
      safe: safe,
      documentWidth: document.width.toDouble(),
      documentHeight: document.height.toDouble(),
      decor: decor,
      bigSheet: big ?? _bigSheet,
      padding: _options.captions ? 28 : 8,
      lineHigh: lineHigh,
    );
    // « Dessiner en grand » is offered where it gives the sheet more room:
    // a sheet that already has the width of the window gains nothing when
    // the pebbles of the top are put away.
    final bigGains =
        laid(decor: worn != null, big: true).sheet.width >
        laid(decor: worn != null, big: false).sheet.width + 8;
    if (_bigSheet && !bigGains) _bigSheet = false;
    var layout = laid(decor: worn != null);
    DecorLayout? around;
    if (worn != null) {
      around = DecorLayout(
        frame: layout.decorFrame,
        sheetAtRest: layout.sheet,
        decor: worn.size,
        decorSheet: worn.sheet,
        clearTop: layout.decorClearTop,
        smallest: DecorLayout.smallestInWindow,
      );
      // Where its pieces would be too small to be looked at, no decor:
      // the sheet takes the room.
      if (!around.pieces) {
        around = null;
        layout = laid(decor: false);
      }
    }
    final decor = around == null ? null : worn;
    final painting = decor == null ? null : DecorPainting(decor, around!);
    _decorPainting = painting;
    _stageOrigin = layout.stage.topLeft;
    final enabled = !_busy && !_confirmationOpen;

    // ——— What is written at the top, from what the window leaves ———
    final nameStyle = galetText(17, bold: true);
    final drawingText = galetTextWidth(context, tr('Mon dessin'), nameStyle);
    final universeText = galetTextWidth(context, tr('Univers'), galetText(16));
    final saveText = galetTextWidth(
      context,
      tr('Enregistrer'),
      GaletSaveButton.style,
    );
    // The loupes are for a mouse: two fingers do it on a tablet. A window
    // too narrow for them keeps the wheel and the keys.
    var loupes = _options.viewControls && !touchFirst;
    int viewCells() => !_options.viewControls ? 0 : (loupes ? 5 : 3);
    int rightCells() =>
        1 + (_options.layers ? 1 : 0) + viewCells() - (bigGains ? 0 : 1) + 2;
    double leftWide({required bool named, required bool universe}) =>
        _galetWide([
          named ? 91 + drawingText : 75,
          if (_choosesUniverse) ...[
            GaletRule.width,
            universe ? 60 + universeText : GaletsLayout.cell,
          ],
        ]);
    double rightWide({required bool named}) => _galetWide([
      for (var index = 0; index < rightCells(); index++) GaletsLayout.cell,
      GaletRule.width,
      if (viewCells() > 0) GaletRule.width,
      6,
      named ? GaletSaveButton.namedWidth(saveText) : GaletsLayout.cell,
    ], padding: 15);
    // The simplest interface writes almost nothing: « Enregistrer » only.
    var drawingNamed = !_options.simpleControls;
    var universeNamed = !_options.simpleControls;
    var saveNamed = true;
    bool fits() =>
        leftWide(named: drawingNamed, universe: universeNamed) +
            rightWide(named: saveNamed) +
            12 <=
        across;
    if (!fits()) universeNamed = false;
    if (!fits()) saveNamed = false;
    if (!fits()) drawingNamed = false;
    if (!fits()) loupes = false;
    final leftWidth = leftWide(named: drawingNamed, universe: universeNamed);
    final rightWidth = rightWide(named: saveNamed);

    // ——— The bubble of the companion, when it has the room ———
    final tip = _galetTip;
    final tipStrong = tip.strong;
    final tipText = tip.text;
    Widget? bubble;
    Widget? bubbleBelow;
    if (!_bigSheet && _options.toolHelp) {
      final room = across - leftWidth - rightWidth - 18 - 18;
      final wanted = GaletBubble.wanted(context, tipStrong, tipText);
      final width = wanted <= room
          ? wanted
          : room >= GaletBubble.narrowest &&
                wanted <= 2 * math.min(room, GaletBubble.widest) - 60
          ? math.min(room, GaletBubble.widest)
          : null;
      if (width != null) {
        bubble = GaletBubble(strong: tipStrong, text: tipText, width: width);
      } else if (tip.urgent) {
        // What matters now — the second click of a shape, a gesture in
        // progress — is said whatever the window: under the pebble where
        // there is no room beside it.
        bubbleBelow = GaletBubble(
          strong: tipStrong,
          text: tipText,
          width: math.min(math.max(leftWidth, 340), across),
          below: true,
        );
      }
    }

    final panel = _galetPanel;
    final anchor = panel == null ? null : _galetAnchor(_galetPanelButton);
    _followGaletPanel(panel, anchor);

    Widget line(double top, Widget child) => Positioned(
      left: GaletsLayout.side,
      right: GaletsLayout.side,
      top: top,
      height: lineHigh,
      child: Center(
        // A line never goes beyond the window: where one more colour than
        // its own asks for a little more room than there is, it is drawn a
        // little smaller.
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );

    return Stack(
      key: _galetsFrame,
      children: [
        if (decor == null)
          Positioned.fill(child: ColoredBox(color: studioBackground))
        else ...[
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            bottom: layout.band,
            child: ValueListenableBuilder<MouseCursor>(
              valueListenable: _besideCursor,
              builder: (context, cursor, child) => MouseRegion(
                cursor: cursor,
                onHover: (event) => _besideCursor.value =
                    _options.decorNames &&
                        _namesOffered &&
                        painting!.nameAt(event.localPosition) != null
                    ? SystemMouseCursors.help
                    : SystemMouseCursors.basic,
                child: child,
              ),
              // Beside the stage of the sheet: what is pressed there may
              // be asking the name of something.
              child: Listener(
                key: const Key('decorBeside'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) =>
                    _decorPressed(event, event.localPosition, beside: true),
                onPointerMove: (event) => _asking.move(event.localPosition),
                onPointerUp: (_) => _asking.lift(),
                onPointerCancel: (_) => _asking.lift(),
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: DecorView(
                        decor: decor,
                        sheetAtRest: layout.sheet,
                        motion: _options.decorMotion,
                        now: widget.clock,
                        resting: () => _gestureOnSheet,
                        clearTop: layout.decorClearTop,
                        smallest: DecorLayout.smallestInWindow,
                        onClock: () => _decorClock.value++,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // The ground goes on, plain, under the line.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: layout.band,
            // In the same room as the decor, at the same hour: the shade
            // of the evening and of the night falls on it too.
            child: ValueListenableBuilder<int>(
              valueListenable: _decorClock,
              builder: (context, _, _) => GaletGround(
                front: decor.front,
                veil: decor.veils[DayMoment.at(decorTime(widget.clock))],
                above: layout.decorFrame,
              ),
            ),
          ),
        ],
        Positioned.fromRect(
          rect: layout.stage,
          child: _readAt(2, _canvas(layout)),
        ),
        // Where the sheet lies when the whole of it is shown: nothing to
        // see or to touch, a mark for whoever measures the studio.
        Positioned.fromRect(
          rect: layout.sheet,
          child: const IgnorePointer(
            child: SizedBox.expand(key: Key('sheetAtRest')),
          ),
        ),
        // The names of the decor: what a screen reader may ask about, and
        // the card of the thing that was asked.
        if (painting != null && _namesOffered)
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            bottom: layout.band,
            // Read last: the room is around the studio, not before it.
            child: _readAt(
              5,
              ValueListenableBuilder<DecorName?>(
                valueListenable: _shownName,
                builder: (context, shown, _) => DecorNameLayer(
                  painting: painting,
                  sheetAtRest: layout.sheet,
                  shown: shown,
                  onAsk: _showName,
                  onClose: _closeName,
                ),
              ),
            ),
          ),
        // A press beside an open panel puts it away, and does nothing else.
        if (panel != null) _galetPanelBarrier(),
        if (!_bigSheet)
          Positioned(
            left: GaletsLayout.side,
            top: layout.top,
            child: _readAt(
              0,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _galetOfDrawing(
                    named: drawingNamed,
                    universeNamed: universeNamed,
                    nameWidth: drawingText,
                    universeWidth: universeText,
                  ),
                  if (bubble != null) ...[const SizedBox(width: 18), bubble],
                ],
              ),
            ),
          ),
        if (bubbleBelow != null)
          Positioned(
            left: GaletsLayout.side,
            top: layout.top + GaletsLayout.topHeight + 10,
            child: _readAt(.5, IgnorePointer(child: bubbleBelow)),
          ),
        Positioned(
          right: GaletsLayout.side,
          top: layout.top,
          child: _readAt(
            1,
            _bigSheet
                ? _galetOfBigSheet(enabled)
                : _galetOfActions(
                    saveNamed: saveNamed,
                    bigSheet: bigGains,
                    loupes: loupes,
                  ),
          ),
        ),
        // What can be done with the chosen element, just above the line;
        // at the top of the sheet when the element itself lies down there:
        // its actions never cover it.
        if (_choosing && _selectedObject != null)
          if (_selectionUnder(
            Rect.fromLTRB(0, layout.lineTop - 76, window.width, layout.lineTop),
            instead: Rect.fromLTWH(
              0,
              _bigSheet ? layout.top : layout.top + GaletsLayout.topHeight + 10,
              window.width,
              66,
            ),
          ))
            Positioned(
              left: GaletsLayout.side,
              right: GaletsLayout.side,
              top: _bigSheet
                  ? layout.top
                  : layout.top + GaletsLayout.topHeight + 10,
              child: _readAt(3, Center(child: _galetOfSelection(across))),
            )
          else
            Positioned(
              left: GaletsLayout.side,
              right: GaletsLayout.side,
              bottom: window.height - layout.lineTop + 10,
              child: _readAt(3, Center(child: _galetOfSelection(across))),
            ),
        line(
          layout.lineTop,
          _readAt(4, _galetLine(context, linePlan, colours: !two)),
        ),
        if (two)
          line(
            layout.lineTop + lineHigh + GaletsLayout.linesGap,
            _readAt(4.2, _galetLine(context, coloursPlan, tools: false)),
          ),
        // An open panel is read just after the pebble of its button.
        if (panel != null && anchor != null)
          Positioned.fill(
            child: _readAt(
              panel == _GaletPanel.drawing ? .25 : 4.5,
              _galetPanelLayer(panel, anchor),
            ),
          ),
      ],
    );
  }

  // A button may have moved since it was last laid out: its panel follows
  // at the next image.
  void _followGaletPanel(_GaletPanel? panel, Rect? anchor) {
    if (panel == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _galetPanel != panel) return;
      if (_galetAnchor(_galetPanelButton) != anchor) setState(() {});
    });
  }

  Widget _galetPanelBarrier() => Positioned.fill(
    child: Listener(
      key: const Key('galetPanelBarrier'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _closeGaletPanel(),
    ),
  );

  /// The studio between two rails: a telephone on its side, and a window
  /// too small for a line. On the left, « Mon dessin », the tools that the
  /// height holds and the drawer of all of them, with the size and
  /// « lequel ». On the right, « Enregistrer », Annuler, Rétablir and the
  /// colours. The sheet has all the rest.
  Widget _galetsRails(BuildContext context, Size window, EdgeInsets safe) {
    final document = _document!;
    _bigSheet = false;
    _galetPalette = GaletPalette.whole;
    final layout = GaletsLayout(
      form: GaletsForm.rails,
      window: window,
      safe: safe,
      documentWidth: document.width.toDouble(),
      documentHeight: document.height.toDouble(),
      decor: false,
    );
    _decorPainting = null;
    _stageOrigin = layout.stage.topLeft;
    final rail = layout.railCell + 8;
    final between = layout.railRight - layout.railLeft - 2 * (rail + 10);
    final tip = _galetTip;
    final panel = _galetPanel;
    final anchor = panel == null ? null : _galetAnchor(_galetPanelButton);
    _followGaletPanel(panel, anchor);
    final selectionAtFoot = _selectionUnder(
      Rect.fromLTRB(
        0,
        layout.sheet.bottom - 72,
        window.width,
        layout.sheet.bottom,
      ),
      instead: Rect.fromLTWH(0, layout.sheet.top, window.width, 72),
    );
    return Stack(
      key: _galetsFrame,
      children: [
        Positioned.fill(child: ColoredBox(color: studioBackground)),
        Positioned.fromRect(
          rect: layout.stage,
          child: _readAt(2, _canvas(layout)),
        ),
        Positioned.fromRect(
          rect: layout.sheet,
          child: const IgnorePointer(
            child: SizedBox.expand(key: Key('sheetAtRest')),
          ),
        ),
        if (panel != null) _galetPanelBarrier(),
        Positioned(
          left: layout.railLeft,
          top: layout.top,
          child: _readAt(0, _galetLeftRail(layout)),
        ),
        Positioned(
          left: layout.railRight - rail,
          top: layout.top,
          child: _readAt(1, _galetRightRail(layout)),
        ),
        // What matters now — the pipette, the second click of a shape — is
        // said over the top of the sheet; the rest waits in the help.
        if (tip.urgent && _options.toolHelp && between >= 200)
          Positioned(
            left: layout.railLeft + rail + 10,
            width: between,
            top: layout.top + 4,
            child: _readAt(
              .5,
              IgnorePointer(
                child: Center(
                  child: GaletBubble(
                    strong: tip.strong,
                    text: tip.text,
                    width: math.min(between, GaletBubble.widest),
                    below: true,
                    tail: false,
                  ),
                ),
              ),
            ),
          ),
        // What can be done with the chosen element, at the foot of the
        // sheet; at its top when the element itself lies at its foot.
        if (_choosing && _selectedObject != null)
          Positioned(
            left: layout.railLeft + rail + 10,
            width: between,
            top: selectionAtFoot ? layout.sheet.top + 6 : null,
            bottom: selectionAtFoot
                ? null
                : window.height - layout.sheet.bottom + 6,
            child: _readAt(
              3,
              // Its sentence too, where it stands beside the actions and
              // takes nothing more of the sheet.
              Center(
                child: _galetOfSelection(
                  between,
                  hint: between >= 560 * galetTextScale(context),
                ),
              ),
            ),
          ),
        if (panel != null && anchor != null)
          Positioned.fill(
            child: _readAt(
              panel == _GaletPanel.drawer ? .25 : 1.5,
              _galetPanelLayer(panel, anchor),
            ),
          ),
      ],
    );
  }

  /// The tools a rail of [places] cells shows: those of the simplest
  /// interface first — the brush, the pot, the stamp, the eraser —, in the
  /// order of the line when all of them hold; and always the tool in hand.
  List<ToolGroup> _railTools(int places) {
    final groups = _options.groups;
    if (places >= groups.length) return groups;
    const first = [
      ToolGroup.brush,
      ToolGroup.fill,
      ToolGroup.stamp,
      ToolGroup.eraser,
    ];
    final ordered = [
      for (final group in first)
        if (groups.contains(group)) group,
      for (final group in groups)
        if (!first.contains(group)) group,
    ];
    final shown = ordered.take(math.max(1, places)).toList();
    final chosen = _tool.group;
    if (!shown.contains(chosen)) shown[shown.length - 1] = chosen;
    return shown;
  }

  Widget _galetLeftRail(GaletsLayout layout) {
    final enabled = !_busy && !_confirmationOpen;
    final cell = layout.railCell;
    final chosen = _tool.group;
    final drawerOpen = _galetPanel == _GaletPanel.drawer;
    final tools = _railTools(layout.railCells - 2);
    return Galet(
      key: const Key('galetLeftRail'),
      vertical: true,
      height: cell + 8,
      padding: const EdgeInsets.all(4),
      gap: layout.railGap,
      children: [
        // « Mon dessin » : the menu of everything that is done with the
        // whole drawing. Just saved, it shows the tick for a moment.
        KeyedSubtree(
          key: const Key('phoneMenu'),
          child: GaletButton(
            key: const Key('myDrawing'),
            label: trf('Mon dessin : {0}', [_documentCaption]),
            hint: tr('Nouveau, ouvrir, exporter, imprimer, aide, options'),
            onPressed: enabled ? _fromPanel(_openPhoneMenu) : null,
            width: cell,
            height: cell,
            child: GaletPortrait(size: cell - 10, cue: _companionCue),
          ),
        ),
        for (final group in tools)
          GaletButton(
            key: Key(group.keyName),
            label: group.label,
            selected: group == chosen,
            onPressed: enabled ? () => _galetTool(group) : null,
            width: cell,
            height: cell,
            child: GaletPicture(art: group.art, size: 32),
          ),
        KeyedSubtree(
          key: _drawerButton,
          child: GaletButton(
            key: const Key('toolDrawer'),
            label: _options.simpleControls
                ? tr('Les outils et la taille')
                : tr('Tous les outils, la taille et la sorte de trait'),
            onPressed: enabled
                ? () => _openGaletPanel(_GaletPanel.drawer)
                : null,
            selected: drawerOpen,
            marksSelection: false,
            expanded: drawerOpen,
            width: cell,
            height: cell,
            child: const GaletPicture(art: EduArt.allTools, size: 30),
          ),
        ),
      ],
    );
  }

  Widget _galetRightRail(GaletsLayout layout) {
    final enabled = !_busy && !_confirmationOpen;
    final cell = layout.railCell;
    final current = _galetColour;
    final coloursOpen =
        _galetPanel == _GaletPanel.colours ||
        (_galetPanel == _GaletPanel.everyColour) ||
        (_galetPanel == _GaletPanel.shades && _shadesButton == _coloursButton);
    // Beside the colour in hand: those chosen last, then those of the
    // line, as many as the height holds.
    final others = <int>[];
    for (final rgb in [
      ..._recentColors.colors.take(2),
      for (final colour in galetColours) colour.rgb,
    ]) {
      if (others.length >= layout.railCells - 4) break;
      if (rgb != current && !others.contains(rgb)) others.add(rgb);
    }
    return Galet(
      key: const Key('galetRightRail'),
      vertical: true,
      height: cell + 8,
      padding: const EdgeInsets.all(4),
      gap: layout.railGap,
      children: [
        GaletSaveButton(
          key: const Key('saveProject'),
          onPressed: _busy ? null : _fromPanel(_saveProject),
          named: false,
          savedJustNow: _savedJustNow,
          unsaved: _dirty,
          size: cell,
        ),
        ..._galetHistory(size: cell),
        KeyedSubtree(
          key: _coloursButton,
          child: GaletSwatch(
            key: const Key('railColour'),
            rgb: current,
            name: trf('{0} : toutes les couleurs', [paintColorName(current)]),
            chosen: true,
            cell: cell,
            diameter: cell - 14,
            expanded: coloursOpen,
            onPressed: enabled
                ? () => _openGaletPanel(_GaletPanel.colours)
                : null,
          ),
        ),
        for (final (index, rgb) in others.indexed)
          KeyedSubtree(
            key: _railSwatchButtons[index],
            child: GaletSwatch(
              key: Key('rail-${rgb.toRadixString(16)}'),
              rgb: rgb,
              name: paintColorName(rgb),
              cell: cell,
              diameter: cell - 16,
              onPressed: enabled ? () => _pickGaletColour(rgb) : null,
              onShades: _railShades(rgb, _railSwatchButtons[index]),
            ),
          ),
      ],
    );
  }

  // What a long press on a swatch of a rail, or of its panel, opens: the
  // family of an elementary colour, beside [button]. None in the simplest
  // interface, which has ten colours and no more.
  VoidCallback? _railShades(int rgb, GlobalKey button) {
    if (_options.simpleControls) return null;
    final index = galetColours.indexWhere((colour) => colour.rgb == rgb);
    if (index < 0 || galetFamilies[index].isEmpty) return null;
    return () =>
        _openGaletPanel(_GaletPanel.shades, family: index, beside: button);
  }

  /// The order in which a screen reader goes through the studio of the
  /// pebbles: « Mon dessin » and the pebbles of the top, the sheet, the
  /// actions of a chosen element, the line, then the things of the decor —
  /// which lie behind everything and would otherwise be read first.
  static Widget _readAt(double order, Widget child) =>
      Semantics(container: true, sortKey: OrdinalSortKey(order), child: child);

  /// What the companion says in its bubble: a few words in bold, then a
  /// sentence. [urgent]: what matters now — the pipette, a gesture in
  /// progress, the second click of a shape — is said whatever the window;
  /// the few words of the tool in hand only where the window has room for
  /// them. (What is done with a chosen element is said in its own pebble,
  /// beside its actions.)
  ({String strong, String text, bool urgent}) get _galetTip {
    if (_helpIsUrgent || _shapeAnchor != null) {
      return (strong: '', text: _toolHelp, urgent: true);
    }
    // The idea the child kept, until the drawing is saved.
    final idea = _keptIdea;
    if (idea != null && _ideaSaves == _successfulSaves) {
      return (strong: tr('Ton idée'), text: idea.sentence, urgent: false);
    }
    final (strong, text) = _tool.tip;
    // « Dessiner sans tenir le bouton » changes how a trait is made.
    final holdFree = _holdFreeHelp;
    return (
      strong: strong,
      text: forTouch(holdFree != null && !_choosing ? holdFree : text),
      urgent: false,
    );
  }

  /// « Une idée ? » (Color 1.5): something to draw, drawn by lot. The one
  /// kept stays in the bubble of the companion until the drawing is saved.
  Future<void> _openIdea() async {
    if (_busy || _confirmationOpen || !_dialogAllowed) return;
    _settleLatch();
    final shown = _ideaSaves == _successfulSaves ? _keptIdea : null;
    final idea = await _guardedDialog<DrawingIdea>(
      () => showIdeaDialog(context, random: _seeds, first: shown),
    );
    if (!mounted || idea == null) return;
    setState(() {
      _keptIdea = idea;
      _ideaSaves = _successfulSaves;
    });
    _focus.requestFocus();
  }

  /// The pebble of the drawing: the companion and « Mon dessin », which
  /// opens what is done with the whole drawing; then « Univers ».
  Widget _galetOfDrawing({
    required bool named,
    required bool universeNamed,
    required double nameWidth,
    required double universeWidth,
  }) {
    final open = _galetPanel == _GaletPanel.drawing;
    return Galet(
      gap: _galetGap,
      children: [
        KeyedSubtree(
          key: _drawingButton,
          child: GaletButton(
            key: const Key('myDrawing'),
            // The line of state went with the panels: what the drawing
            // holds, and whether it is saved, is said here and at the top
            // of the panel.
            label: trf('Mon dessin : {0}', [_documentCaption]),
            hint: tr('Nouveau, ouvrir, exporter, imprimer, aide, options'),
            tip: !named,
            onPressed: _busy
                ? null
                : () => _openGaletPanel(_GaletPanel.drawing),
            selected: open,
            marksSelection: false,
            expanded: open,
            width: named ? 91 + nameWidth : 75,
            padding: EdgeInsets.only(left: 4, right: named ? 12 : 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GaletPortrait(cue: _companionCue),
                SizedBox(width: named ? 10 : 6),
                if (named) ...[
                  Text(
                    tr('Mon dessin'),
                    maxLines: 1,
                    style: galetText(
                      17,
                      bold: true,
                      color: open ? studioGreen : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                GaletChevron(
                  up: open,
                  size: 15,
                  color: open ? studioGreen : null,
                ),
              ],
            ),
          ),
        ),
        if (_choosesUniverse) ...[
          const GaletRule(),
          GaletButton(
            key: const Key('openUniverses'),
            label: tr('Univers'),
            tip: !universeNamed,
            onPressed: _busy ? null : _fromPanel(_openUniverses),
            width: universeNamed ? 60 + universeWidth : GaletsLayout.cell,
            padding: universeNamed
                ? const EdgeInsets.only(left: 8, right: 14)
                : EdgeInsets.zero,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GaletPicture(art: EduArt.universes, size: 30),
                if (universeNamed) ...[
                  const SizedBox(width: 8),
                  Text(tr('Univers'), maxLines: 1, style: galetText(16)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// The pebble of the right: the film and the layers; the view; Annuler
  /// and Rétablir; « Enregistrer ».
  Widget _galetOfActions({
    required bool saveNamed,
    required bool bigSheet,
    required bool loupes,
  }) {
    final view = _viewEnabled;
    return Galet(
      gap: _galetGap,
      padding: const EdgeInsets.fromLTRB(8, 6, 7, 6),
      children: [
        GaletPictureButton(
          key: const Key('replayDrawing'),
          art: EduArt.film,
          label: tr('Revoir ton dessin se faire tout seul'),
          onPressed: _canReplay ? _fromPanel(_showReplay) : null,
        ),
        if (_options.layers)
          GaletPictureButton(
            key: const Key('layersButton'),
            art: EduArt.layers,
            label: trf('Calques : tu dessines sur {0}', [
              layerName(_document!.activeLayer, _document!.layers),
            ]),
            onPressed: _busy || _confirmationOpen
                ? null
                : _fromPanel(_openLayers),
          ),
        const GaletRule(),
        if (_options.viewControls) ...[
          if (loupes) ...[
            GaletPictureButton(
              key: const Key('zoomOut'),
              art: EduArt.zoomOut,
              label: tr('Éloigner la feuille'),
              onPressed: view ? _fromPanel(() => _zoom(1 / 1.25)) : null,
            ),
            GaletPictureButton(
              key: const Key('zoomIn'),
              art: EduArt.zoomIn,
              label: tr('Rapprocher la feuille'),
              onPressed: view ? _fromPanel(() => _zoom(1.25)) : null,
            ),
          ],
          // It answers only when the sheet is seen from closer, or moved:
          // at rest it says that the whole sheet is shown. The view
          // changes without building the studio again: it listens.
          ValueListenableBuilder<int>(
            valueListenable: _viewRebuild,
            builder: (context, _, _) => GaletPictureButton(
              key: const Key('fitPage'),
              art: EduArt.wholeSheet,
              label: tr('Voir toute la feuille'),
              onPressed: view && !(_view?.isFit ?? true)
                  ? _fromPanel(_fitView)
                  : null,
            ),
          ),
          GaletPictureButton(
            key: const Key('panPage'),
            art: EduArt.moveSheet,
            label: tr('Déplacer la feuille'),
            selected: _panning,
            marksSelection: true,
            onPressed: view ? _fromPanel(_togglePan) : null,
          ),
          if (bigSheet)
            GaletPictureButton(
              key: const Key('bigSheet'),
              art: EduArt.bigSheet,
              label: tr('Dessiner en grand'),
              onPressed: view ? _fromPanel(_toggleBigSheet) : null,
            ),
          const GaletRule(),
        ],
        ..._galetHistory(),
        const SizedBox(width: 6),
        GaletSaveButton(
          key: const Key('saveProject'),
          onPressed: _busy ? null : _fromPanel(_saveProject),
          named: saveNamed,
          savedJustNow: _savedJustNow,
          unsaved: _dirty,
        ),
      ],
    );
  }

  List<Widget> _galetHistory({double size = GaletsLayout.cell}) => [
    GaletPictureButton(
      key: const Key('undo'),
      art: EduArt.undo,
      label: tr('Annuler le dernier geste'),
      cell: size,
      onPressed: _canUndo ? _fromPanel(() => _history(false)) : null,
    ),
    GaletPictureButton(
      key: const Key('redo'),
      art: EduArt.redo,
      label: tr('Rétablir le geste annulé'),
      cell: size,
      onPressed: !_busy && _document!.canRedo
          ? _fromPanel(() => _history(true))
          : null,
    ),
  ];

  /// « Dessiner en grand » : the pebbles of the top are put away, but for
  /// Annuler, Rétablir and the button that brings them back.
  Widget _galetOfBigSheet(bool enabled) => Galet(
    gap: _galetGap,
    vertical: true,
    children: [
      ..._galetHistory(),
      GaletPictureButton(
        key: const Key('bigSheet'),
        art: EduArt.bigSheet,
        label: tr('Retrouver tous les panneaux'),
        selected: true,
        marksSelection: true,
        onPressed: enabled ? _fromPanel(_toggleBigSheet) : null,
      ),
    ],
  );

  void _togglePan() {
    _finishStroke();
    setState(() => _panning = !_panning);
    _focus.requestFocus();
  }

  /// The actions on the chosen element, in a pebble of their own, after
  /// the sentence that says how it is moved and what a colour does to it.
  Widget _galetOfSelection(double room, {bool hint = true}) => RepaintBoundary(
    child: Container(
      key: const Key('galetSelection'),
      constraints: BoxConstraints(maxWidth: math.min(640.0, room)),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: studioSurface,
        borderRadius: galetCorners(60),
        boxShadow: galetFloatShadow(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: _selectionToolbar(compact: true, showHint: hint),
      ),
    ),
  );

  /// Whether the chosen element, as the view shows it, lies in [band] of
  /// the window — where the pebble of its actions would cover it — and
  /// leaves [instead] free, where the pebble then goes. False while the
  /// view is not known yet.
  bool _selectionUnder(Rect band, {required Rect instead}) {
    final bounds = _selectedPaintBounds;
    final view = _view;
    if (bounds == null || view == null || !_choosing) return false;
    final shown = Rect.fromLTRB(
      view.left + bounds.left * view.scale,
      view.top + bounds.top * view.scale,
      view.left + bounds.right * view.scale,
      view.top + bounds.bottom * view.scale,
    ).shift(_stageOrigin);
    // An element as tall as the sheet is covered wherever the pebble
    // stands: it stays where a child expects it.
    return shown.overlaps(band) && !shown.overlaps(instead);
  }

  /// The name of a colour as the pebbles say it: one of the line or of its
  /// families by the name a child gives it, any other by what it looks
  /// like.
  String _colourName(int rgb) => galetColourName(rgb) ?? paintColorName(rgb);

  /// The sizes to press, side by side: five dots as large as the trait
  /// they give; three for a text or a stamp, and three for the trait of
  /// the simplest interface. Empty when the tool has nothing to size.
  /// [cell]: how large each button is.
  List<Widget> _galetSizeChoices({double cell = 60, double gap = 4}) {
    final enabled = !_busy && !_confirmationOpen;
    final sized = _galetSized;
    final simple = _options.simpleControls;
    final colour = Color(0xff000000 | _color);
    final pale = galetPale(_color);
    Widget dot(double diameter) => Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        color: colour,
        shape: BoxShape.circle,
        border: pale ? Border.all(color: studioSwatchRing, width: 1) : null,
      ),
    );
    // A cell of the line holds a smaller dot than a button of a panel.
    final most = cell - 20;
    List<Widget> spaced(List<Widget> buttons) => [
      for (final (index, button) in buttons.indexed) ...[
        if (index > 0 && gap > 0) SizedBox(width: gap),
        button,
      ],
    ];
    if (sized == null || sized.placed) {
      final forStamp = sized?.forStamp ?? false;
      final forEraser = sized?.forEraser ?? false;
      final value = sized == null
          ? null
          : forEraser
          ? _eraserSize
          : (forStamp ? _stampSize : _textSize);
      final what = forEraser
          ? tr('de la gomme')
          : forStamp
          ? tr('du tampon')
          : tr('du texte');
      // Without anything to size, the simplest interface keeps its three
      // dots where they are, asleep: nothing moves on its line.
      if (sized == null && !simple) return const [];
      return spaced([
        for (final size in ObjectSize.values)
          GaletButton(
            key: Key(
              sized == null ? 'brush-${size.name}' : 'size-${size.name}',
            ),
            label: sized == null
                ? trf('Taille {0} : {1}', [tr('du trait'), size.label])
                : trf('Taille {0} : {1}', [what, size.label]),
            selected: size == value,
            framed: true,
            width: cell,
            height: cell,
            onPressed: !enabled || sized == null
                ? null
                : () {
                    setState(() {
                      _galetPanel = null;
                      if (forEraser) {
                        _eraserSize = size;
                      } else if (forStamp) {
                        _stampSize = size;
                      } else {
                        _textSize = size;
                      }
                    });
                    _sound(StudioSound.tool);
                    _focus.requestFocus();
                  },
            child: forEraser
                ? _eraserDot(math.min(most, 2 * eraserPixels(size) + 4))
                : dot(math.min(most, 12.0 + 8 * size.index)),
          ),
      ]);
    }
    if (simple) {
      // Three sizes to press instead of five.
      final value = _galetWidth <= 9
          ? ObjectSize.small
          : _galetWidth <= 21
          ? ObjectSize.medium
          : ObjectSize.large;
      return spaced([
        for (final size in ObjectSize.values)
          GaletButton(
            key: Key('brush-${size.name}'),
            label: trf('Taille {0} : {1}', [tr('du trait'), size.label]),
            selected: size == value,
            framed: true,
            width: cell,
            height: cell,
            onPressed: enabled
                ? () => _pickGaletWidth(switch (size) {
                    ObjectSize.small => 6,
                    ObjectSize.medium => 14,
                    ObjectSize.large => 30,
                  })
                : null,
            child: dot(math.min(most, const [9.0, 20.0, 34.0][size.index])),
          ),
      ]);
    }
    final chosen = galetWidthIndex(_galetWidth);
    const diameters = [5.0, 9.0, 14.0, 20.0, 28.0];
    return spaced([
      for (final (index, width) in galetWidths.indexed)
        GaletButton(
          key: Key('width-$index'),
          label: trf('Taille {0} sur {1}', [index + 1, galetWidths.length]),
          selected: index == chosen,
          framed: true,
          width: cell,
          height: cell,
          onPressed: enabled ? () => _pickGaletWidth(width) : null,
          child: dot(math.min(most, diameters[index])),
        ),
    ]);
  }

  /// The size of the eraser as it shows on the sheet: a ring as wide as it.
  Widget _eraserDot(double diameter) => Container(
    width: diameter,
    height: diameter,
    decoration: BoxDecoration(
      color: const Color(0xffffffff),
      shape: BoxShape.circle,
      border: Border.all(color: studioGreen, width: 2),
    ),
  );

  String get _galetSizeName {
    final sized = _galetSized;
    return sized == null
        ? tr('Rien à régler pour cet outil')
        : sized.forEraser
        ? tr('Taille de la gomme')
        : sized.placed
        ? (sized.forStamp ? tr('Taille du tampon') : tr('Taille du texte'))
        : tr('Taille du trait');
  }

  /// A line: the tools, the two settings — how big, and which one —, then
  /// the colours. Only the tool in hand has its name written, and only
  /// where the window leaves the room. In a window taller than wide the
  /// line is two: its [tools] with their settings, and its [colours].
  Widget _galetLine(
    BuildContext context,
    _GaletLinePlan plan, {
    bool tools = true,
    bool colours = true,
  }) {
    final enabled = !_busy && !_confirmationOpen;
    final groups = _options.groups;
    final simple = _options.simpleControls;
    final chosen = _tool.group;
    final current = _galetColour;
    final palette = plan.palette;
    final swatch = palette.swatchOf(current);
    final cell = plan.cell;
    final large = cell > GaletsLayout.cell;
    final named = plan.named;
    final toolStyle = galetText(
      large ? 18 : 16,
      bold: true,
      color: studioGreen,
    );
    // The ends of the line give a little of their room before any button
    // is drawn smaller.
    final across = MediaQuery.sizeOf(context).width - 2 * GaletsLayout.side;
    final ends = (10 - math.max(0.0, plan.inner + 20 - across) / 2).clamp(
      4.0,
      10.0,
    );
    final sized = _galetSized;
    final pale = galetPale(_color);
    final sizeOpen = _galetPanel == _GaletPanel.size;
    final whichOpen = _galetPanel == _GaletPanel.which;
    final everyOpen = _galetPanel == _GaletPanel.everyColour;
    final whichOffered = _galetWhichOffered;
    final stamp = _tool == StudioTool.stamp ? _currentStamp : null;
    final witness = ToolVariants.witness(
      tool: _tool,
      brush: _brushTool,
      magic: _magic,
      shape: _newShape,
      rgb: _color,
      pour: _pourKind,
      secondRgb: _previousColor,
      outline: pale ? studioSwatchRing : null,
    );
    // The dot of the size button: as large as the trait is wide, between
    // the smallest and the largest of the five.
    final dot = sized == null
        ? 9.0
        : sized.forEraser
        ? 10.0 + 4 * _eraserSize.index.toDouble()
        : sized.placed
        ? 10.0 + 4 * (sized.forStamp ? _stampSize : _textSize).index.toDouble()
        : (5 +
                  15 *
                      math.log(
                        _galetWidth.clamp(galetWidths.first, galetWidths.last) /
                            galetWidths.first,
                      ) /
                      math.log(galetWidths.last / galetWidths.first))
              .toDouble();
    return Galet(
      key: Key(tools ? 'galetLine' : 'galetColours'),
      height: cell + 16,
      padding: EdgeInsets.symmetric(horizontal: ends, vertical: 8),
      gap: 1,
      children: [
        if (tools) ...[
          for (final group in groups)
            GaletButton(
              key: Key(group.keyName),
              label: group.label,
              selected: group == chosen,
              tip: !(named && group == chosen),
              onPressed: enabled ? () => _galetTool(group) : null,
              width: named && group == chosen
                  ? (large ? 86 : 70) + plan.nameWidth
                  : cell,
              height: cell,
              padding: named && group == chosen
                  ? EdgeInsets.only(
                      left: large ? 14 : 12,
                      right: large ? 22 : 18,
                    )
                  : EdgeInsets.zero,
              child: named && group == chosen
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GaletPicture(art: group.art, size: large ? 40 : 32),
                        SizedBox(width: large ? 10 : 8),
                        Text(group.label, maxLines: 1, style: toolStyle),
                      ],
                    )
                  : GaletPicture(art: group.art, size: large ? 40 : 30),
            ),
          // What a shorter name leaves of the room of the longest.
          if (named) SizedBox(width: plan.longest - plan.nameWidth),
          const GaletRule(),
          if (simple)
            // Three sizes in view: nothing to open.
            ..._galetSizeChoices(cell: cell, gap: 1)
          else
            KeyedSubtree(
              key: _sizeButton,
              child: GaletButton(
                key: const Key('galetSize'),
                label: _galetSizeName,
                onPressed: enabled && sized != null
                    ? () => _openGaletPanel(_GaletPanel.size)
                    : null,
                selected: sizeOpen,
                marksSelection: false,
                expanded: sized == null ? null : sizeOpen,
                width: 52,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 20,
                      child: Center(
                        child: Container(
                          width: dot,
                          height: dot,
                          decoration: BoxDecoration(
                            color: Color(0xff000000 | _color),
                            shape: BoxShape.circle,
                            border: pale
                                ? Border.all(color: studioSwatchRing, width: 1)
                                : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    GaletChevron(color: sizeOpen ? studioGreen : null),
                  ],
                ),
              ),
            ),
          KeyedSubtree(
            key: _whichButton,
            child: GaletButton(
              key: const Key('galetWhich'),
              label: whichOffered
                  ? _galetWhichName
                  : tr('Rien à choisir pour cet outil'),
              onPressed: enabled && whichOffered
                  ? () => _openGaletPanel(_GaletPanel.which)
                  : null,
              selected: whichOpen,
              marksSelection: false,
              expanded: whichOffered ? whichOpen : null,
              width: 66,
              height: cell,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 36,
                    height: 32,
                    child: Center(
                      child: stamp != null
                          // On its light round in pebbles of the night.
                          ? galetOnDisc(
                              StampPreview(stamp: stamp, rgb: _color, size: 32),
                              spread: 3,
                            )
                          : witness != null
                          ? CustomPaint(
                              size: const Size(34, 22),
                              painter: witness,
                            )
                          : Container(
                              width: 18,
                              height: 3,
                              decoration: BoxDecoration(
                                color: studioQuietMark,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  GaletChevron(color: whichOpen ? studioGreen : null),
                ],
              ),
            ),
          ),
        ],
        if (tools && colours) const GaletRule(),
        if (colours) ...[
          for (final index in palette.shown)
            KeyedSubtree(
              key: _swatchButtons[index],
              child: GaletSwatch(
                key: Key('color-${galetColours[index].rgb.toRadixString(16)}'),
                rgb: galetColours[index].rgb,
                name: galetColours[index].name,
                chosen: swatch == index,
                ticked: galetColours[index].rgb == current,
                cell: cell,
                diameter: large ? 42 : 32,
                onPressed: enabled
                    ? () => _pickGaletColour(galetColours[index].rgb)
                    : null,
                // The simplest interface has ten colours and no more.
                onShades: simple || palette.family(index).isEmpty
                    ? null
                    : () => _openGaletPanel(_GaletPanel.shades, family: index),
              ),
            ),
          // A colour that the line does not offer — that of an element, of
          // an older drawing, one found in the field of the older
          // children — takes the last place while it is in hand.
          if (swatch == null)
            GaletSwatch(
              key: Key('color-${current.toRadixString(16)}'),
              rgb: current,
              name: _colourName(current),
              chosen: true,
              cell: cell,
              diameter: large ? 42 : 32,
              onPressed: enabled ? () => _pickGaletColour(current) : null,
            ),
          // « Toutes les couleurs, pour les grands » : where an adult
          // asked for it.
          if (_options.everyColour)
            KeyedSubtree(
              key: _everyColourButton,
              child: GaletButton(
                key: const Key('everyColour'),
                label: tr('Toutes les couleurs'),
                onPressed: enabled
                    ? () => _openGaletPanel(_GaletPanel.everyColour)
                    : null,
                selected: everyOpen,
                marksSelection: false,
                expanded: everyOpen,
                width: cell,
                height: cell,
                child: const GaletRainbow(size: 30),
              ),
            ),
        ],
      ],
    );
  }

  // A tool of the line, of a rail or of the drawer: chosen, and what was
  // open is put away.
  void _galetTool(ToolGroup group) {
    if (_galetPanel != null) setState(() => _galetPanel = null);
    _selectGroup(group);
  }

  Widget _galetPanelLayer(_GaletPanel panel, Rect anchor) => GaletPanel(
    key: Key('galetPanel-${panel.name}'),
    anchor: anchor,
    side: _rails
        ? (panel == _GaletPanel.drawer
              ? GaletPanelSide.right
              : GaletPanelSide.left)
        : (panel == _GaletPanel.drawing
              ? GaletPanelSide.below
              : GaletPanelSide.above),
    gap: panel == _GaletPanel.shades ? 16 : 14,
    padding: EdgeInsets.all(
      panel == _GaletPanel.shades || panel == _GaletPanel.drawer ? 10 : 14,
    ),
    label: switch (panel) {
      _GaletPanel.drawing => tr('Mon dessin'),
      _GaletPanel.size => tr('Taille'),
      _GaletPanel.which => _galetWhichTitle,
      _GaletPanel.shades => tr('Nuances'),
      _GaletPanel.drawer => tr('Les outils'),
      _GaletPanel.colours => tr('Les couleurs'),
      _GaletPanel.everyColour => tr('Toutes les couleurs'),
    },
    child: switch (panel) {
      _GaletPanel.drawing => _galetDrawingPanel(),
      _GaletPanel.size => _galetSizePanel(),
      _GaletPanel.which => _galetWhichPanel(),
      _GaletPanel.shades => _galetShadesPanel(),
      _GaletPanel.drawer => _galetDrawerPanel(),
      _GaletPanel.colours => _galetColoursPanel(),
      _GaletPanel.everyColour => _galetEveryColourPanel(),
    },
  );

  static Widget _galetPanelRule() => Container(
    height: 1.5,
    margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
    color: studioLine,
  );

  /// « Mon dessin » : what the drawing holds, then what is done with the
  /// whole of it, in large buttons; help, options and « À propos » under a
  /// line. With enlarged letters the buttons grow and stand two by two.
  Widget _galetDrawingPanel() {
    final free = !_busy;
    final scale = galetTextScale(context).clamp(1.0, 2.0);
    final tileWide = 116.0 + 84 * (scale - 1);
    final tileHigh = 84.0 + 22 * (scale - 1);
    final columns = scale > 1.3 ? 2 : 3;
    Widget tile(String key, String name, EduArt art, VoidCallback action) =>
        GaletTile(
          key: Key(key),
          name: name,
          width: tileWide,
          height: tileHigh,
          picture: GaletPicture(art: art, size: 36),
          onPressed: free ? _fromPanel(action) : null,
        );
    final path = _currentPath;
    return SizedBox(
      width: columns * tileWide + (columns - 1) * 6,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(6, 2, 6, _options.statusLine ? 3 : 10),
            child: Text(
              path == null
                  ? _documentCaption
                  : '$_documentTitle · $_documentCaption',
              key: const Key('drawingCaption'),
              style: galetText(14, color: studioCaption),
            ),
          ),
          // What the line under the sheet said in the studio of before:
          // the last thing that happened to the drawing.
          if (_options.statusLine)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
              child: ValueListenableBuilder<String>(
                valueListenable: _statusLine,
                builder: (context, status, _) => Text(
                  status,
                  key: const Key('drawingStatus'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: galetText(12.5, color: studioStatusText),
                ),
              ),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              tile('newProject', tr('Nouveau'), EduArt.newPage, _newDrawing),
              if (_options.opensFiles)
                tile('openProject', tr('Ouvrir'), EduArt.folder, _openProject),
              if (_gallery != null)
                tile(
                  'openGallery',
                  tr('Mes dessins'),
                  EduArt.gallery,
                  _openGallery,
                ),
              if (_options.opensFiles)
                tile(
                  'importImage',
                  tr('Sur une image'),
                  EduArt.onPicture,
                  _importImage,
                ),
              tile('drawingIdea', tr('Une idée ?'), EduArt.idea, _openIdea),
              tile(
                'drawingToPage',
                tr('Mon coloriage'),
                EduArt.toPage,
                _drawingToPage,
              ),
              if (_options.exports)
                tile(
                  'exportImage',
                  tr('Exporter'),
                  EduArt.exportImage,
                  _chooseExport,
                ),
              if (_options.printing)
                tile(
                  'printDrawing',
                  tr('Imprimer'),
                  EduArt.printer,
                  _printDrawing,
                ),
            ],
          ),
          _galetPanelRule(),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (_options.headerHelp)
                tile('showHelp', tr('Aide'), EduArt.help, _showHelp),
              tile('openOptions', tr('Options'), EduArt.options, _openOptions),
              // Always there: the privacy policy is reached through it.
              tile('aboutColor', tr('À propos'), EduArt.about, _showAbout),
            ],
          ),
        ],
      ),
    );
  }

  /// The size, in a panel: its name, then the sizes to press.
  Widget _galetSizePanel() {
    if (_galetSized == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GaletHeading(_galetSizeName),
        const SizedBox(height: 10),
        Row(mainAxisSize: MainAxisSize.min, children: _galetSizeChoices()),
      ],
    );
  }

  /// « Lequel » : the sorts of trait, the magics, the shapes, how the pot
  /// pours, the stamps — each with its name —, and for what has an inside,
  /// whether it is filled and which colour a swatch then changes.
  Widget _galetWhichPanel() {
    final enabled = !_busy && !_confirmationOpen;
    final stamps = _tool == StudioTool.stamp;
    final variants = !_choosing && _hasVariants && !stamps;
    final scale = galetTextScale(context).clamp(1.0, 2.0);
    final room = MediaQuery.sizeOf(context).width - 24 - 28;
    final tile = 104.0 + 60 * (scale - 1);
    final columns = math.max(2, math.min(5, ((room + 4) / (tile + 4)).floor()));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GaletHeading(_galetWhichTitle),
        const SizedBox(height: 10),
        if (variants)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: columns * tile + (columns - 1) * 4,
            ),
            child: _toolVariants(
              style: ToolVariantStyle.tiles,
              tileWidth: tile,
            ),
          ),
        if (stamps) _galetStamps(enabled, room: room, scale: scale),
        if (_canFill) ...[
          if (variants) _galetPanelRule(),
          _galetInside(enabled),
        ],
      ],
    );
  }

  // The stamps of the catalogue, in the colour in hand, with their names;
  // then the two buttons that turn the next one.
  Widget _galetStamps(
    bool enabled, {
    required double room,
    required double scale,
  }) {
    StampCatalog? catalog;
    try {
      catalog = StampCatalog.instance;
    } catch (_) {
      // The catalogue comes from the core; the studio stays usable
      // without it.
    }
    // The theme that is shown: the one last opened, else that of the stamp in
    // hand.
    final theme = _stampTheme ?? StampTheme.holding(catalog?[_stampId]);
    final tile = 92.0 + 50 * (scale - 1);
    final columns = math.max(2, math.min(6, ((room + 4) / (tile + 4)).floor()));
    return SizedBox(
      width: columns * tile + (columns - 1) * 4,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (catalog != null)
            StampThemeBar(
              catalog: catalog,
              shown: theme,
              own: _ownStamps,
              rgb: _color,
              onChanged: enabled
                  ? (theme) => setState(() => _stampTheme = theme)
                  : null,
            ),
          if (catalog != null)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final stamp in theme.of(catalog, _ownStamps))
                  GaletTile(
                    key: Key('stamp-${stamp.key}'),
                    // Those of the child have a number for a name.
                    name: _ownStamps.numbered(stamp.id)?.label ?? stamp.label,
                    label:
                        _ownStamps.numbered(stamp.id)?.label ??
                        trf('Tampon {0}', [stamp.label]),
                    selected: stamp.id == _stampId,
                    width: tile,
                    height: 92 + 20 * (scale - 1),
                    fontSize: 13.5,
                    picture: galetOnDisc(
                      StampPreview(stamp: stamp, rgb: _color, size: 54),
                      spread: 4,
                    ),
                    onPressed: enabled
                        ? () {
                            setState(() {
                              _galetPanel = null;
                              _stampId = stamp.id;
                            });
                            _sound(StudioSound.tool);
                            _focus.requestFocus();
                          }
                        : null,
                  ),
              ],
            ),
          if (theme == StampTheme.mine)
            OwnStampButtons(
              onMake: enabled ? _fromPanel(_drawingToStamp) : null,
              onRemove: enabled && _ownStamps.numbered(_stampId) != null
                  ? _fromPanel(_removeStamp)
                  : null,
            ),
          _galetPanelRule(),
          _galetStampTurns(enabled),
        ],
      ),
    );
  }

  // « Tourner » and « Retourner » : how the next stamp is posed.
  Widget _galetStampTurns(bool enabled) {
    final look = _stampLook;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        GaletWideButton(
          key: const Key('turnStamp'),
          name: tr('Tourner'),
          selected: look.rotation != 0,
          picture: const GaletPicture(art: EduArt.turn, size: 32),
          onPressed: enabled
              ? () {
                  setState(() => _stampEighths = (_stampEighths + 1) % 8);
                  _sound(StudioSound.tool);
                }
              : null,
        ),
        GaletWideButton(
          key: const Key('mirrorStamp'),
          name: tr('Retourner'),
          selected: look.mirrorX,
          picture: const GaletPicture(art: EduArt.mirror, size: 32),
          onPressed: enabled
              ? () {
                  setState(() => _stampMirrored = !_stampMirrored);
                  _sound(StudioSound.tool);
                }
              : null,
        ),
      ],
    );
  }

  // The inside of a shape: filled or not, and which of its two colours a
  // swatch changes.
  Widget _galetInside(bool enabled) => Wrap(
    spacing: 4,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Semantics(
          label: tr('Remplir la forme'),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 48,
                child: Checkbox(
                  key: const Key('fillShapeCheckbox'),
                  value: _filled,
                  onChanged: enabled
                      ? (value) => _setFilled(value ?? false)
                      : null,
                ),
              ),
              Text(tr('Remplir'), style: galetText(15)),
            ],
          ),
        ),
      ),
      for (final target in PaintColorTarget.values)
        GaletButton(
          key: ValueKey('paint-target-${target.name}'),
          label: target == PaintColorTarget.stroke
              ? tr('La couleur du trait')
              : tr('La couleur de l’intérieur'),
          selected: _colorTarget == target,
          framed: true,
          tip: false,
          height: 48,
          corners: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          onPressed: enabled
              ? () => setState(() => _colorTarget = target)
              : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: target == PaintColorTarget.fill
                      ? Color(0xff000000 | _fillColor)
                      : null,
                  border: Border.all(
                    color: target == PaintColorTarget.stroke
                        ? Color(0xff000000 | _color)
                        : studioSwatchRing,
                    width: target == PaintColorTarget.stroke ? 4 : 1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                target == PaintColorTarget.stroke
                    ? tr('Trait')
                    : tr('Intérieur'),
                style: galetText(15),
              ),
            ],
          ),
        ),
    ],
  );

  /// The shades of a colour, from the lightest to the darkest: in a small
  /// column right above its swatch of the line; side by side beside a
  /// rail, which has the height of a telephone.
  Widget _galetShadesPanel() {
    final enabled = !_busy && !_confirmationOpen;
    final current = _galetColour;
    final shades = [
      for (final shade in _galetPalette.family(_galetFamily))
        Padding(
          padding: const EdgeInsets.all(1),
          child: GaletSwatch(
            key: Key('nuance-${shade.rgb.toRadixString(16)}'),
            rgb: shade.rgb,
            name: shade.name,
            chosen: shade.rgb == current,
            cell: 52,
            diameter: 38,
            onPressed: enabled ? () => _pickGaletColour(shade.rgb) : null,
          ),
        ),
    ];
    return _rails
        ? Row(mainAxisSize: MainAxisSize.min, children: shades)
        : Column(mainAxisSize: MainAxisSize.min, children: shades);
  }

  /// The drawer of a rail: every tool with its name, then the size and
  /// « lequel » of the tool in hand.
  Widget _galetDrawerPanel() {
    final enabled = !_busy && !_confirmationOpen;
    final groups = _options.groups;
    final chosen = _tool.group;
    final scale = galetTextScale(context).clamp(1.0, 1.6);
    // Five sizes side by side; wider with enlarged letters, as far as the
    // window goes.
    final wide = math.min(
      (5 * 48.0 + 4 * 4) * scale,
      math.max(5 * 48.0 + 4 * 4, MediaQuery.sizeOf(context).width - 130),
    );
    final columns = scale > 1.3 || groups.length == 4 ? 2 : 3;
    final tile = (wide - (columns - 1) * 4) / columns;
    final sizes = _galetSizeChoices(cell: 48);
    final stamps = _tool == StudioTool.stamp;
    final variants = !_choosing && _hasVariants && !stamps;
    return SizedBox(
      width: wide,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final group in groups)
                GaletTile(
                  key: Key('drawer-${group.keyName}'),
                  name: group.label,
                  selected: group == chosen,
                  width: tile,
                  height: 64 + 14 * (scale - 1),
                  fontSize: 13,
                  picture: GaletPicture(art: group.art, size: 32),
                  onPressed: enabled ? () => _galetTool(group) : null,
                ),
            ],
          ),
          if (sizes.isNotEmpty && _galetSized != null) ...[
            _galetPanelRule(),
            Semantics(
              container: true,
              label: _galetSizeName,
              child: Row(mainAxisSize: MainAxisSize.min, children: sizes),
            ),
          ],
          if (variants) ...[
            _galetPanelRule(),
            Semantics(
              container: true,
              label: _galetWhichTitle,
              child: _toolVariants(style: ToolVariantStyle.cells),
            ),
          ],
          if (stamps) ...[
            _galetPanelRule(),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                GaletWideButton(
                  key: const Key('chooseStamp'),
                  name: tr('Choisir un tampon'),
                  picture: _currentStamp == null
                      ? GaletPicture(art: ToolGroup.stamp.art, size: 32)
                      : galetOnDisc(
                          StampPreview(
                            stamp: _currentStamp!,
                            rgb: _color,
                            size: 34,
                          ),
                          spread: 3,
                        ),
                  onPressed: enabled ? _fromPanel(_chooseStamp) : null,
                ),
                _galetStampTurns(enabled),
              ],
            ),
          ],
          if (_canFill && (!_choosing || _selectedObject != null)) ...[
            _galetPanelRule(),
            _galetInside(enabled),
          ],
        ],
      ),
    );
  }

  /// The colours of a rail: the ten elementary colours, side by side; a
  /// long press on one opens its shades. Where an adult asked for it, the
  /// button of every colour.
  Widget _galetColoursPanel() {
    final enabled = !_busy && !_confirmationOpen;
    final current = _galetColour;
    final family = GaletPalette.whole.swatchOf(current);
    return SizedBox(
      width: 5 * 52.0 + 4 * 2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              for (final (index, colour) in galetColours.indexed)
                GaletSwatch(
                  key: Key('color-${colour.rgb.toRadixString(16)}'),
                  rgb: colour.rgb,
                  name: colour.name,
                  chosen: family == index,
                  ticked: colour.rgb == current,
                  cell: 52,
                  diameter: 38,
                  onPressed: enabled
                      ? () => _pickGaletColour(colour.rgb)
                      : null,
                  onShades: _railShades(colour.rgb, _coloursButton),
                ),
            ],
          ),
          if (_options.everyColour) ...[
            _galetPanelRule(),
            GaletWideButton(
              key: const Key('everyColour'),
              name: tr('Toutes les couleurs'),
              picture: const GaletRainbow(size: 30),
              onPressed: enabled
                  ? () => _openGaletPanel(_GaletPanel.everyColour)
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  /// « Toutes les couleurs », for the older children: the field of every
  /// colour and the band of greys, where a press takes the colour under
  /// the finger; the colours chosen last; the pipette, which takes a
  /// colour of the drawing; and « Mélanger », which opens the dialog where
  /// a colour is found or mixed.
  Widget _galetEveryColourPanel() {
    final enabled = !_busy && !_confirmationOpen;
    final current = _galetColour;
    // A telephone has little height: a lower field, and no title.
    final low = MediaQuery.sizeOf(context).height < 460;
    final recent = _recentColors.colors.take(low ? 6 : 7).toList();
    return SizedBox(
      width: 336,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!low) ...[
            GaletHeading(tr('Toutes les couleurs')),
            const SizedBox(height: 10),
          ],
          Semantics(
            container: true,
            label: tr(
              'Champ de couleurs : touche une couleur pour la prendre. « Mélanger » la règle avec le clavier.',
            ),
            child: GaletColourField(
              onColour: enabled ? _pickGaletColour : null,
              height: low ? 96 : 168,
              greys: low ? 26 : 34,
            ),
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final rgb in recent)
                  GaletSwatch(
                    key: Key('recent-${rgb.toRadixString(16)}'),
                    rgb: rgb,
                    name: trf('Couleur récente : {0}', [_colourName(rgb)]),
                    chosen: rgb == current,
                    onPressed: enabled ? () => _pickGaletColour(rgb) : null,
                  ),
              ],
            ),
          ],
          _galetPanelRule(),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              GaletWideButton(
                key: const Key('pickPaintColor'),
                name: tr('Pipette'),
                label: tr('Pipette : reprendre une couleur du dessin'),
                selected: _picking,
                picture: const GaletPicture(art: EduArt.pipette, size: 30),
                onPressed: enabled ? _fromPanel(_togglePicking) : null,
              ),
              GaletWideButton(
                key: const Key('morePaintColors'),
                name: tr('Mélanger'),
                picture: const GaletPicture(art: EduArt.palette, size: 30),
                onPressed: enabled ? _fromPanel(_mixGaletColour) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A telephone on its side, as opposed to a tablet or a computer: the
  /// studio then has a layout of its own.
  bool _phoneLayout(BuildContext context) =>
      touchFirst && phoneRoom(View.of(context), MediaQuery.sizeOf(context));

  /// What « Mon dessin » says of the drawing, on its button and at the top
  /// of what it opens: how many elements, and whether they are saved. What the
  /// child made: the untouched zones and the lines of a colouring page are
  /// not counted, a zone that the paint pot coloured is.
  String get _documentCaption =>
      '${elementCount(_document!.madeCount)} · ${_dirty
          ? tr('modifications non enregistrées')
          : _currentPath == null
          ? tr('nouvelle feuille')
          : tr('projet enregistré')}';

  String get _documentTitle => _currentPath == null
      ? tr('Mon dessin')
      : StudioFiles.fileName(_currentPath!);

  Future<void> _openPhoneMenu() async {
    if (_busy || _confirmationOpen) return;
    _settleLatch();
    final entries = [
      PhoneMenuEntry(
        id: 'newProject',
        name: tr('Nouveau'),
        picture: (size) => GaletPicture(art: EduArt.newPage, size: size),
        enabled: true,
      ),
      if (_options.opensFiles)
        PhoneMenuEntry(
          id: 'openProject',
          name: tr('Ouvrir'),
          picture: (size) => GaletPicture(art: EduArt.folder, size: size),
          enabled: true,
        ),
      if (_gallery != null)
        PhoneMenuEntry(
          id: 'openGallery',
          name: tr('Mes dessins'),
          picture: (size) => GaletPicture(art: EduArt.gallery, size: size),
          enabled: true,
        ),
      if (_options.opensFiles)
        PhoneMenuEntry(
          id: 'importImage',
          name: tr('Sur une image'),
          picture: (size) => GaletPicture(art: EduArt.onPicture, size: size),
          enabled: true,
        ),
      PhoneMenuEntry(
        id: 'drawingIdea',
        name: tr('Une idée ?'),
        picture: (size) => GaletPicture(art: EduArt.idea, size: size),
        enabled: true,
      ),
      PhoneMenuEntry(
        id: 'drawingToPage',
        name: tr('Mon coloriage'),
        picture: (size) => GaletPicture(art: EduArt.toPage, size: size),
        enabled: true,
      ),
      if (_options.exports)
        PhoneMenuEntry(
          id: 'exportImage',
          name: tr('Exporter'),
          picture: (size) => GaletPicture(art: EduArt.exportImage, size: size),
          enabled: true,
        ),
      if (_options.printing)
        PhoneMenuEntry(
          id: 'printDrawing',
          name: tr('Imprimer'),
          picture: (size) => GaletPicture(art: EduArt.printer, size: size),
          enabled: true,
        ),
      PhoneMenuEntry(
        id: 'replayDrawing',
        name: tr('Revoir'),
        picture: (size) => GaletPicture(art: EduArt.film, size: size),
        enabled: _canReplay,
      ),
      if (_options.layers)
        PhoneMenuEntry(
          id: 'layersButton',
          name: tr('Calques'),
          picture: (size) => GaletPicture(art: EduArt.layers, size: size),
          enabled: true,
        ),
      // The loupes and the hand are for a mouse: two fingers do it on a
      // telephone. In a small window of a computer they wait here.
      if (_options.viewControls && !touchFirst) ...[
        PhoneMenuEntry(
          id: 'zoomOut',
          name: tr('Éloigner'),
          picture: (size) => GaletPicture(art: EduArt.zoomOut, size: size),
          enabled: _viewEnabled,
        ),
        PhoneMenuEntry(
          id: 'zoomIn',
          name: tr('Rapprocher'),
          picture: (size) => GaletPicture(art: EduArt.zoomIn, size: size),
          enabled: _viewEnabled,
        ),
        PhoneMenuEntry(
          id: 'panPage',
          name: tr('Déplacer'),
          picture: (size) => GaletPicture(art: EduArt.moveSheet, size: size),
          enabled: _viewEnabled,
        ),
      ],
      if (_options.viewControls)
        PhoneMenuEntry(
          id: 'fitPage',
          name: tr('Toute la feuille'),
          picture: (size) => GaletPicture(art: EduArt.wholeSheet, size: size),
          enabled: _viewEnabled && _view != null && !_view!.isFit,
        ),
      if (_options.headerHelp)
        PhoneMenuEntry(
          id: 'showHelp',
          name: tr('Aide'),
          picture: (size) => GaletPicture(art: EduArt.help, size: size),
          enabled: true,
        ),
      if (_choosesUniverse)
        PhoneMenuEntry(
          id: 'openUniverses',
          name: tr('Univers'),
          picture: (size) => GaletPicture(art: EduArt.universes, size: size),
          enabled: true,
        ),
      PhoneMenuEntry(
        id: 'openOptions',
        name: tr('Options'),
        picture: (size) => GaletPicture(art: EduArt.options, size: size),
        enabled: true,
      ),
      // Always there: the privacy policy is reached through it.
      PhoneMenuEntry(
        id: 'aboutColor',
        name: tr('À propos'),
        picture: (size) => GaletPicture(art: EduArt.about, size: size),
        enabled: true,
      ),
    ];
    _colorDialogChanged(true);
    String? chosen;
    try {
      chosen = await showPhoneMenu(
        context,
        title: _documentTitle,
        caption: _documentCaption,
        entries: entries,
      );
    } finally {
      _colorDialogChanged(false);
    }
    if (!mounted || chosen == null) return;
    switch (chosen) {
      case 'newProject':
        unawaited(_newDrawing());
      case 'openProject':
        unawaited(_openProject());
      case 'openGallery':
        unawaited(_openGallery());
      case 'importImage':
        unawaited(_importImage());
      case 'drawingIdea':
        unawaited(_openIdea());
      case 'drawingToPage':
        unawaited(_drawingToPage());
      case 'exportImage':
        unawaited(_chooseExport());
      case 'printDrawing':
        unawaited(_printDrawing());
      case 'replayDrawing':
        unawaited(_showReplay());
      case 'layersButton':
        unawaited(_openLayers());
      case 'zoomOut':
        _zoom(1 / 1.25);
      case 'zoomIn':
        _zoom(1.25);
      case 'panPage':
        _togglePan();
      case 'fitPage':
        _fitView();
      case 'showHelp':
        unawaited(_showHelp());
      case 'openUniverses':
        unawaited(_openUniverses());
      case 'openOptions':
        unawaited(_openOptions());
      case 'aboutColor':
        unawaited(_showAbout());
    }
  }

  Widget _selectionToolbar({required bool compact, bool showHint = true}) =>
      SelectionToolbar(
        compact: compact,
        showHint: showHint,
        selectedKind: _selectedObject?.kind,
        keepsOwnColours:
            _selectedObject != null && _keepsOwnColours(_selectedObject!),
        clickMoves: _options.clicksHold,
        carried: _latch == _Latch.move,
        // Without the layers of the complete interface, « Ordre » does not
        // send an element to another one, nor to the locked layers of a
        // colouring page.
        hasSeveralLayers:
            _options.layers &&
            _document!.layers.where((layer) => !layer.locked).length > 1,
        canBringForward: _canBringForward,
        canSendBackward: _canSendBackward,
        canMoveLayerUp: _canMoveSelectionLayer(1),
        canMoveLayerDown: _canMoveSelectionLayer(-1),
        onOrder: _orderSelection,
        onShrink: _canResizeSelection(_StudioCore._shrinkFactor)
            ? () => _resizeSelection(_StudioCore._shrinkFactor)
            : null,
        onGrow: _canResizeSelection(_StudioCore._growFactor)
            ? () => _resizeSelection(_StudioCore._growFactor)
            : null,
        onEditText: _canEditText ? _editSelectedText : null,
        onDuplicate: _canEditSelection ? _duplicateSelection : null,
        onDelete: _canEditSelection ? _deleteSelection : null,
        onTurn: _canEditSelection ? () => _turnSelection(math.pi / 4) : null,
        onMirror: _canEditSelection ? _mirrorSelection : null,
      );
}

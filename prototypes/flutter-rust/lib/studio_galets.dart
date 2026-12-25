// SPDX-License-Identifier: MIT
// The studio and its pebbles (cut out of main.dart in Color 1.5, line for
// line): the lines of « galets » around the sheet and the rails of a
// telephone; the panels that they open are in studio_panels.dart. They show
// the state of the studio and call its commands; they keep none of their own.
part of 'main.dart';

class _DrawingStudioState extends _StudioCore
    with
        _StudioView,
        _StudioDecor,
        _StudioSelection,
        _StudioTools,
        _StudioPot,
        _StudioHint,
        _StudioGestures,
        _StudioWindows,
        _StudioSheet,
        _StudioKeyboard,
        _StudioPanels {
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
        onShrink: _canResizeSelection(_shrinkFactor)
            ? () => _resizeSelection(_shrinkFactor)
            : null,
        onGrow: _canResizeSelection(_growFactor)
            ? () => _resizeSelection(_growFactor)
            : null,
        onEditText: _canEditText ? _editSelectedText : null,
        onDuplicate: _canEditSelection ? _duplicateSelection : null,
        onDelete: _canEditSelection ? _deleteSelection : null,
        onTurn: _canEditSelection ? () => _turnSelection(math.pi / 4) : null,
        onMirror: _canEditSelection ? _mirrorSelection : null,
      );
}

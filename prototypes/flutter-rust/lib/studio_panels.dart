// SPDX-License-Identifier: MIT
// What the pebbles open: the panels of the drawing, of the sizes, of the
// choices of a tool, of the shades, the drawer and the colours of a
// telephone, and its menu. The pebbles themselves are in studio_galets.dart.
part of 'main.dart';

mixin _StudioPanels
    on
        _StudioCore,
        _StudioView,
        _StudioDecor,
        _StudioSelection,
        _StudioTools,
        _StudioPot,
        _StudioGestures,
        _StudioWindows {
  // ——— « Les galets » (Color 1.2, galets.dart) ———

  /// The frame of the pebbles, and the buttons that open a panel: a panel
  /// is laid beside its button, wherever the window put it.
  final _galetsFrame = GlobalKey(debugLabel: 'galets');
  final _drawingButton = GlobalKey(debugLabel: 'Mon dessin');
  final _sizeButton = GlobalKey(debugLabel: 'taille');
  final _whichButton = GlobalKey(debugLabel: 'lequel');
  late final _swatchButtons = [
    for (var index = 0; index < galetColours.length; index++)
      GlobalKey(debugLabel: 'godet $index'),
  ];

  final _drawerButton = GlobalKey(debugLabel: 'tiroir');
  final _coloursButton = GlobalKey(debugLabel: 'couleurs');
  final _everyColourButton = GlobalKey(debugLabel: 'toutes les couleurs');
  late final _railSwatchButtons = [
    for (var index = 0; index < galetColours.length; index++)
      GlobalKey(debugLabel: 'godet du rail $index'),
  ];
  int _galetFamily = 0;
  GlobalKey? _shadesButton;
  GaletPalette _galetPalette = GaletPalette.whole;

  void _toggleBigSheet() {
    if (_busy || _confirmationOpen || !_options.viewControls) return;
    _finishStroke();
    setState(() => _bigSheet = !_bigSheet);
    _focus.requestFocus();
  }

  // ——— « Les galets » (Color 1.2): the studio of every window ———
  //
  // The sheet first. In a wide window: two pebbles at the top, one line at
  // the bottom, and what a button opens beside it (galets.dart). In a
  // window taller than wide: two lines. On a telephone and in a window too
  // small for a line: two rails beside the sheet, and a drawer. The decor
  // of the universe has the whole window behind the sheet, less the band
  // of the line.

  void _openGaletPanel(_GaletPanel panel, {int family = 0, GlobalKey? beside}) {
    if (_busy || _confirmationOpen) return;
    _settleLatch();
    _finishStroke();
    _closeName();
    setState(() {
      final same =
          _galetPanel == panel &&
          (panel != _GaletPanel.shades || _galetFamily == family);
      _galetPanel = same ? null : panel;
      _galetFamily = family;
      if (panel == _GaletPanel.shades) {
        _shadesButton = beside ?? _swatchButtons[family];
      }
    });
  }

  // What a button of a panel does: the panel goes, then the action.
  VoidCallback? _fromPanel(VoidCallback? action) => action == null
      ? null
      : () {
          if (_galetPanel != null) setState(() => _galetPanel = null);
          action();
        };

  /// Where [button] stands in the frame of the pebbles; null before it was
  /// laid out.
  Rect? _galetAnchor(GlobalKey button) {
    final box = button.currentContext?.findRenderObject();
    final frame = _galetsFrame.currentContext?.findRenderObject();
    if (box is! RenderBox || frame is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: frame) & box.size;
  }

  bool get _rails => _galetsForm == GaletsForm.rails;

  GlobalKey get _galetPanelButton => switch (_galetPanel!) {
    _GaletPanel.drawing => _drawingButton,
    _GaletPanel.size => _sizeButton,
    _GaletPanel.which => _whichButton,
    _GaletPanel.shades => _shadesButton ?? _swatchButtons[_galetFamily],
    _GaletPanel.drawer => _drawerButton,
    _GaletPanel.colours => _coloursButton,
    _GaletPanel.everyColour => _rails ? _coloursButton : _everyColourButton,
  };

  /// The colour the swatches show as chosen: the inside of shapes when
  /// that is what a colour changes, the colour in hand otherwise.
  int get _galetColour =>
      _canFill && _colorTarget == PaintColorTarget.fill ? _fillColor : _color;

  void _pickGaletColour(int rgb) {
    if (_busy || _confirmationOpen) return;
    _recentColors.remember(rgb);
    setState(() {
      _galetPanel = null;
      // A colour chosen is the choice: the pipette that was waiting has
      // nothing left to fetch.
      _picking = false;
      _chooseColor(rgb);
    });
    _sound(StudioSound.colour);
    _focus.requestFocus();
  }

  /// The choices of a tool of 1.1, where the sentence of help stands: the
  /// tip of the brush, the magic, the shape. They take its place as the
  /// actions of a chosen element take it, so that the sheet keeps its size.
  Widget _toolVariants({
    required ToolVariantStyle style,
    double tileWidth = 104,
  }) {
    final enabled = !_busy && !_confirmationOpen;
    return ToolVariants(
      key: const Key('toolVariants'),
      style: style,
      tileWidth: tileWidth,
      tool: _tool,
      brush: _brushTool,
      magic: _magic,
      shape: _newShape,
      rgb: _color,
      // In a panel of the pebbles, a choice made puts the panel away.
      onBrush: enabled
          ? (tip) {
              setState(() {
                _brushTool = tip;
                _galetPanel = null;
              });
              _sound(StudioSound.tool);
            }
          : null,
      onMagic: enabled
          ? (magic) {
              setState(() {
                _magic = magic;
                _galetPanel = null;
              });
              _sound(StudioSound.tool);
            }
          : null,
      onShape: enabled
          ? (shape) {
              setState(() {
                _newShape = shape;
                _galetPanel = null;
              });
              if (_tool == StudioTool.shapes) {
                _sound(StudioSound.tool);
              } else {
                _selectTool(StudioTool.shapes);
              }
            }
          : null,
      onTool: !enabled
          ? null
          : (tool) {
              setState(() => _galetPanel = null);
              _selectTool(tool);
            },
      pour: _pourKind,
      secondRgb: _previousColor,
      onPour: enabled
          ? (kind) {
              setState(() {
                _pourKind = kind;
                _galetPanel = null;
              });
              _sound(StudioSound.tool);
            }
          : null,
    );
  }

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

  Widget _galetPanelBarrier() => Positioned.fill(
    child: Listener(
      key: const Key('galetPanelBarrier'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _closeGaletPanel(),
    ),
  );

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

  void _togglePan() {
    _finishStroke();
    setState(() => _panning = !_panning);
    _focus.requestFocus();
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
}

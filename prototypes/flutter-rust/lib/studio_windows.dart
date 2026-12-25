// SPDX-License-Identifier: MIT
// The dialogs that the studio opens: a text, the stamps, the layers, the
// options, the help, « Gribouille », the film. Each runs under the guard of
// studio_core.dart: nothing is drawn behind it.
part of 'main.dart';

mixin _StudioWindows
    on _StudioCore, _StudioSelection, _StudioTools, _StudioGestures {
  // Where a confirmed text goes: its lines broken to the sheet's width, its
  // box as close as possible to the anchor. Null when it cannot stand on the
  // sheet at this size.
  PlacedText? _placeText(
    String text,
    double size,
    DocumentPoint anchor, {
    int font = 0,
  }) {
    final document = _document!;
    return placeText(
      text,
      size: size,
      anchor: anchor,
      pageWidth: document.width.toDouble(),
      pageHeight: document.height.toDouble(),
      font: font,
    );
  }

  // The sheet is never changed until the characters are confirmed, and the
  // dialog does not close on a text that the sheet cannot hold: the words
  // stay in it with the reason.
  @override
  Future<void> _createText(DocumentPoint anchor) async {
    _settleLatch();
    if (!_dialogAllowed) return;
    final document = _document!;
    double sizeOf(ObjectSize choice) =>
        textSizeFor(choice, width: document.width, height: document.height);
    final entry = await _guardedDialog(
      () => showTextEntryDialog(
        context,
        initialSize: _textSize,
        initialFont: _textFont,
        screenKeyboard: _options.keysOnScreen,
        onKeyStruck: _keyStruck,
        problem: (text, choice, font) =>
            _placeText(text, sizeOf(choice), anchor, font: font) == null
            ? _textTooLarge
            : null,
      ),
    );
    if (entry == null || !mounted || !identical(document, _document)) return;
    _textSize = entry.size;
    _textFont = entry.font;
    try {
      final size = sizeOf(entry.size);
      final placed = _placeText(entry.text, size, anchor, font: entry.font);
      if (placed == null) {
        _showProblem(StudioProblem.notice(_textTooLarge));
        return;
      }
      document.addText(
        placed.first,
        placed.second,
        text: placed.text,
        rgb: _color,
        size: size,
        font: entry.font,
      );
      setState(_refreshAfterMutation);
      // The bell of the typewriter: the text is on the sheet.
      _sound(StudioSound.bell);
    } catch (error) {
      _error(error, message: tr('Ce texte n’a pas pu être posé.'));
    }
  }

  /// A key of the typewriter for each character typed in a text, its space
  /// bar for a space or a new line (Color 1.3).
  void _keyStruck(bool space) =>
      _sound(space ? StudioSound.space : StudioSound.text);

  bool get _canEditText =>
      _canEditSelection && _selectedObject?.kind == VectorKind.text;

  // Characters and size change together, in one step that Annuler reverses.
  Future<void> _editSelectedText() async {
    _settleLatch();
    if (!_canEditText || !_dialogAllowed) return;
    final document = _document!;
    final index = _selectedIndex!;
    final object = _selectedObject!;
    final currentSize = nearestTextSize(
      object.width,
      width: document.width,
      height: document.height,
    );
    // Keeping the same choice keeps the exact size of this text.
    double sizeOf(ObjectSize choice) => choice == currentSize
        ? object.width
        : textSizeFor(choice, width: document.width, height: document.height);
    final bounds = _boundsForObject(index, object);
    final anchor = DocumentPoint(bounds.left, bounds.top);
    final entry = await _guardedDialog(
      () => showTextEntryDialog(
        context,
        initialText: object.text ?? '',
        initialSize: currentSize,
        initialFont: object.font,
        editing: true,
        screenKeyboard: _options.keysOnScreen,
        onKeyStruck: _keyStruck,
        problem: (text, choice, font) =>
            _placeText(text, sizeOf(choice), anchor, font: font) == null
            ? _textTooLarge
            : null,
      ),
    );
    if (entry == null ||
        !mounted ||
        !identical(document, _document) ||
        _selectedIndex != index ||
        !identical(_selectedObject, object)) {
      return;
    }
    try {
      final size = sizeOf(entry.size);
      final placed = _placeText(entry.text, size, anchor, font: entry.font);
      if (placed == null) {
        _showProblem(StudioProblem.notice(_textTooLarge));
        return;
      }
      final changed = document.setText(
        index,
        placed.first,
        placed.second,
        text: placed.text,
        rgb: object.rgb,
        size: size,
        font: entry.font,
      );
      setState(() {
        if (changed) _refreshAfterMutation();
        _reselect(index);
      });
      if (changed) _sound(StudioSound.bell);
    } catch (error) {
      _error(error, message: tr('Ce texte n’a pas pu être changé.'));
    }
  }

  Future<void> _chooseStamp() async {
    _settleLatch();
    if (!_dialogAllowed) return;
    try {
      final catalog = StampCatalog.instance;
      final chosen = await _guardedDialog(
        () => showStampDialog(
          context,
          catalog: catalog,
          selected: _stampId,
          rgb: _color,
          own: _ownStamps,
        ),
      );
      if (chosen == null || !mounted) return;
      switch (chosen) {
        case makeOwnStamp:
          await _drawingToStamp();
        case removeOwnStamp:
          await _removeStamp();
        default:
          setState(() => _stampId = chosen);
      }
    } catch (error) {
      _error(error, message: tr('Les tampons ne sont pas disponibles.'));
    }
  }

  /// « Mon dessin en tampon » (Color 1.5): what is on the sheet becomes a
  /// stamp of « Mes tampons », at once in hand. The sheet does not change.
  Future<void> _drawingToStamp() async {
    _settleLatch();
    if (!_dialogAllowed) return;
    _finishStroke();
    if (_ownStamps.full) {
      _showProblem(
        StudioProblem.notice(
          trf(
            'Tu as déjà {0} tampons à toi. Retires-en un pour en faire un autre.',
            ['${OwnStamps.capacity}'],
          ),
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
    });
    try {
      final drawing = await stampDrawingOf(_document!);
      if (!mounted) return;
      if (drawing == null) {
        _showProblem(
          StudioProblem.notice(
            tr(
              'Dessine d’abord quelque chose : ton dessin deviendra un tampon.',
            ),
          ),
        );
        return;
      }
      final stamp = _ownStamps.add(drawing);
      setState(() {
        _stampId = stamp.number;
        _stampTheme = StampTheme.mine;
      });
      final kept = await _ownStamps.written;
      if (!mounted) return;
      _showProblem(
        StudioProblem.notice(
          kept
              ? tr('Ton dessin est devenu un tampon : pose-le où tu veux.')
              : tr(
                  'Ce tampon n’a pas pu être gardé : il servira jusqu’à la fermeture de Color.',
                ),
        ),
      );
      _react();
    } on PictureTooBusy {
      _showProblem(
        StudioProblem.notice(
          tr('Il y a trop de détails dans ce dessin pour en faire un tampon.'),
        ),
      );
    } catch (error) {
      _error(error, message: tr('Le tampon n’a pas pu être préparé.'));
    } finally {
      _releaseBusy();
    }
  }

  /// Takes the stamp in hand off « Mes tampons », after a question.
  Future<void> _removeStamp() async {
    _settleLatch();
    final stamp = _ownStamps.numbered(_stampId);
    final art = _currentStamp;
    if (!_dialogAllowed || stamp == null || art == null) return;
    final removed = await _guardedDialog(
      () => confirmStampRemoval(context, stamp, art),
    );
    if (!mounted || removed != true) return;
    setState(() {
      _ownStamps.remove(stamp);
      _stampId = _ownStamps.stamps.firstOrNull?.number ?? 0;
      _stampTheme = StampTheme.mine;
    });
    _sound(StudioSound.tool);
  }

  /// New objects always land on a layer that can be seen: when the layer
  /// that receives them is hidden, the nearest visible one takes over. A
  /// locked layer, which holds a colouring page, never does: nothing is
  /// drawn on it. Choosing where to draw is a view state, never an edit, so
  /// this is safe after an undo or when a project opens. False when every
  /// layer to draw on is hidden, which only a project written elsewhere can
  /// bring.
  @override
  bool _followVisibleLayer(RustDocument document) {
    final layers = document.layers;
    final position = layers.indexWhere(
      (layer) => layer.id == document.activeLayer,
    );
    if (position < 0) return false;
    // The active layer is never a locked one: the core sees to it.
    if (layers[position].visible) return true;
    for (var distance = 1; distance < layers.length; distance++) {
      for (final other in [position + distance, position - distance]) {
        if (other >= 0 &&
            other < layers.length &&
            layers[other].visible &&
            !layers[other].locked) {
          document.setActiveLayer(layers[other].id);
          return true;
        }
      }
    }
    return false;
  }

  void _layerEdit(void Function(RustDocument document) edit) {
    final document = _document;
    if (document == null || _busy) return;
    final before = document.undoCount;
    try {
      edit(document);
    } catch (error) {
      _error(
        error,
        message: tr('Ce changement de calque n’a pas pu être fait.'),
      );
    }
    _followVisibleLayer(document);
    setState(() {
      // Choosing where to draw is not an edit: nothing to save or to undo.
      _refreshAfterEdits(before);
      _revision++;
    });
  }

  Future<void> _openLayers() async {
    _settleLatch();
    if (!_dialogAllowed || !_options.layers) return;
    _finishStroke();
    setState(() => _setSelection(null));
    await _guardedDialog<void>(
      () => showDialog<void>(
        context: context,
        builder: (_) => FitDialog(
          child: LayersDialog(
            actions: LayerPanelActions(
              layers: () => _document!.layers,
              activeLayer: () => _document!.activeLayer,
              // The page of a colouring page is locked: it can be hidden and
              // shown, never chosen, erased or moved. The panel offers none of
              // that; these guards keep a stale command from reaching the core.
              select: (id) => _layerEdit((document) {
                final position = document.layers.indexWhere(
                  (layer) => layer.id == id,
                );
                if (position < 0 || document.layers[position].locked) return;
                if (!document.layers[position].visible) {
                  document.setLayerVisible(position, true);
                }
                document.setActiveLayer(id);
              }),
              add: () => _layerEdit((document) => document.addLayer()),
              remove: (position) => _layerEdit((document) {
                final layers = document.layers;
                if (layers[position].locked) return;
                // The sheet never ends up with hidden layers only: before the
                // last visible layer to draw on goes, its nearest neighbour
                // that is one is shown. Two steps for Annuler, and each of them
                // leaves a sheet to see. The page is no layer to draw on.
                final others = [
                  for (var other = 0; other < layers.length; other++)
                    if (other != position && !layers[other].locked) other,
                ];
                if (others.isNotEmpty &&
                    layers[position].visible &&
                    !others.any((other) => layers[other].visible)) {
                  others.sort(
                    (a, b) =>
                        (a - position).abs().compareTo((b - position).abs()),
                  );
                  document.setLayerVisible(others.first, true);
                }
                document.removeLayer(position);
              }),
              // No layer passes the page: the core refuses such a move.
              move: (from, to) => _layerEdit((document) {
                if (!canMoveLayer(document.layers, from, to)) return;
                document.reorderLayer(from, to);
              }),
              setVisible: (position, visible) => _layerEdit(
                (document) => document.setLayerVisible(position, visible),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAbout() async {
    // Native menu callbacks can arrive again while a Flutter dialog is open.
    if (!mounted || _busy || _confirmationOpen) return;
    _finishStroke();
    await _guardedDialog<void>(
      () => showAboutColorDialog(
        context,
        hasGallery: _gallery != null,
        exports: _options.exports,
        layers: _options.layers,
        images: _options.opensFiles,
      ),
    );
  }

  Future<void> _showHelp() async {
    // Same guard as the other dialogs: nothing is edited behind it.
    if (!mounted || _busy || _confirmationOpen) return;
    _finishStroke();
    await _guardedDialog<void>(
      () => showHelpDialog(
        context,
        hasGallery: _gallery != null,
        options: _options,
      ),
    );
  }

  /// « Options » : the choices of the adult, behind a calculation when the
  /// adult has asked for one. They apply at once; nothing of the drawing is
  /// touched.
  Future<void> _openOptions() async {
    _settleLatch();
    if (!_dialogAllowed) return;
    _finishStroke();
    var closedByItself = false;
    final exit = await _guardedDialog<OptionsExit>(() async {
      if (_options.guarded) {
        final door = await showAdultGate(context);
        if (!mounted || door != AdultGate.opened) {
          closedByItself = door == AdultGate.closedAfterWrongAnswers;
          return OptionsExit.closed;
        }
      }
      if (!mounted) return OptionsExit.closed;
      return showOptionsDialog(context, store: _optionsStore);
    });
    if (!mounted) return;
    if (closedByItself) {
      // The door never closes without a word.
      _showProblem(StudioProblem.notice(forTouch(_doorClosed)));
      return;
    }
    // The two dialogs that the simplest interface keeps only here.
    switch (exit) {
      case OptionsExit.help:
        await _showHelp();
      case OptionsExit.about:
        await _showAbout();
      case OptionsExit.scribble:
        await _scribble();
      case OptionsExit.closed || null:
        break;
    }
  }

  /// « Gribouille » (Color 1.5): a sheet as large as the window, where a
  /// child of two draws with every finger. The usual question comes first
  /// when the drawing is not saved; each trait joins the document as it
  /// ends, and what remains afterwards is a drawing like any other.
  Future<void> _scribble() async {
    _settleLatch();
    if (!_dialogAllowed) return;
    _finishStroke();
    final (width, height) = scribbleSheet(MediaQuery.sizeOf(context));
    setState(() => _busy = true);
    RustDocument? replacement;
    var ready = false;
    try {
      if (!await _confirmProceed() || !mounted) return;
      replacement = RustDocument(width: width, height: height);
      await _clearRecovery();
      if (!mounted) return;
      _replaceDocument(replacement, null);
      replacement = null;
      ready = true;
    } catch (error) {
      _error(
        error,
        message: tr('La nouvelle feuille n’a pas pu être préparée.'),
      );
    } finally {
      replacement?.dispose();
      _releaseBusy();
    }
    if (!ready || !mounted) return;
    bool drawn(void Function(RustDocument document) add) {
      final document = _document;
      if (!mounted || document == null) return false;
      try {
        add(document);
        setState(_refreshAfterMutation);
        return true;
      } catch (_) {
        // The sheet is full, or the device is: the trait goes, the drawing
        // stays.
        return false;
      }
    }

    await _guardedDialog<void>(
      () => Navigator.of(context).push(
        scribbleRoute(
          sheet: Size(width.toDouble(), height.toDouble()),
          sounds: _options.sounds ? widget.sounds : null,
          random: debugMarkSeeds?.call(),
          onTrait: (points, rgb, width) => drawn(
            (document) => document.addStroke(points, rgb: rgb, width: width),
          ),
          onStamp: (stamp, box, rgb) => drawn(
            (document) => document.addStamp(
              DocumentPoint(box.left, box.top),
              DocumentPoint(box.right, box.bottom),
              stamp: stamp,
              rgb: rgb,
            ),
          ),
        ),
      ),
    );
  }

  static String get _doorClosed => tr(
    'Trois résultats faux : les options restent fermées. Clique de nouveau sur Options pour réessayer.',
  );

  // The film has something to show on a layer that is seen: an element that
  // the child drew, or a zone of a colouring page that the paint pot
  // coloured. The rest of the page is there from its first frame.
  bool get _canReplay =>
      !_busy && !_confirmationOpen && _document!.madePaintOrder.isNotEmpty;

  /// « Le dessin qui se refait tout seul » : the elements of the sheet are
  /// redrawn one after the other, in a dialog. The drawing is not changed.
  /// The page of a colouring page is there from the first frame, its zones
  /// white: those that the paint pot coloured take their colour one after
  /// the other, then what the child drew is redrawn.
  Future<void> _showReplay() async {
    _settleLatch();
    if (!_dialogAllowed || _document!.madePaintOrder.isEmpty) return;
    _finishStroke();
    final document = _document!;
    final scene = ReplayScene.fromDocumentOrder(
      all: _strokes,
      paintOrder: document.paintOrder,
      width: document.width,
      height: document.height,
      paperRgb: document.paperRgb,
      background: _backgroundImage,
      fixedLayers: document.lockedLayers,
      lineLayers: document.lockedLayers.difference({document.pageZoneLayer}),
    );
    var takenAway = false;
    await _guardedDialog<void>(
      () => showReplayDialog(
        context,
        scene: scene,
        onStarted: () => _sound(StudioSound.film),
        onFinished: () => _sound(StudioSound.bravo),
        onTakeAway: _options.exports ? () => takenAway = true : null,
      ),
    );
    if (takenAway && mounted) await _takeFilm(scene);
  }

  /// « Emporter le film » (Color 1.5): the film that was just seen, in a
  /// file. The drawing is not changed, and cannot be while it is made.
  Future<void> _takeFilm(ReplayScene scene) async {
    if (_busy || _confirmationOpen || _document == null) return;
    setState(() => _busy = true);
    final kind = widget.files.filmKind;
    FilmPictures? pictures;
    FilmMaker? maker;
    String? draft;
    try {
      final path = await widget.files.chooseFilm(
        kind,
        currentPath: _currentPath,
      );
      if (path == null || !mounted) return;
      draft = await widget.files.draftFor(path);
      pictures = FilmPictures(scene, longest: kind.longest);
      maker = switch (kind) {
        FilmKind.gif => GifMaker(draft, pictures.width, pictures.height),
        FilmKind.video => await VideoMaker.begin(
          draft,
          pictures.width,
          pictures.height,
        ),
      };
      var shown = -1;
      bool progress(double done) {
        if (!mounted) return false;
        final hundredths = (done * 100).floor();
        if (hundredths != shown) {
          shown = hundredths;
          setState(
            () => _busyLabel = trf('Je prépare ton film : {0} %', [hundredths]),
          );
        }
        return true;
      }

      progress(0);
      await WidgetsBinding.instance.endOfFrame;
      if (!await makeFilm(pictures, maker, kind: kind, onProgress: progress)) {
        return;
      }
      await widget.files.deliver(draft, path, kind.mime);
      if (!mounted) return;
      final place = widget.files.shownPath(path);
      setState(() => _status = () => trf('Film enregistré : {0}', [place]));
      _sound(StudioSound.printed);
      _showProblem(
        StudioProblem.notice(
          kind == FilmKind.video
              ? tr('Ton film est prêt : c’est une vidéo.')
              : tr('Ton film est prêt : c’est une image qui bouge.'),
        ),
      );
    } on CopyNotHandedOver {
      // The person closed the system's panel: nothing to say.
    } catch (error) {
      _error(error, message: tr('Le film n’a pas pu être préparé.'));
    } finally {
      await maker?.dispose();
      pictures?.dispose();
      if (draft != null) await widget.files.dropDraft(draft);
      _releaseBusy();
    }
  }
}

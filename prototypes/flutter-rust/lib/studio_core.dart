// SPDX-License-Identifier: MIT
// The heart of the studio: what all of its parts share — the options, what
// the child holds in hand, the gesture in progress, the view, the notices —,
// its birth and its end, and what follows every change of the drawing.
//
// The studio is one state, cut into parts that are read from the bottom up:
//
//   studio_documents   the drawing and its file
//   studio_core        what every part shares (this file)
//   studio_view        zoom, two fingers, the hand that moves the sheet
//   studio_decor       the universe, and the names of the things around
//   studio_selection   the chosen element
//   studio_tools       the tools, the colours, the pipette, the eraser
//   studio_pot         the paint pot and its preview
//   studio_hint        « la pointe » and what a press would do
//   studio_gestures    a press, a move, a release
//   studio_windows     the dialogs
//   studio_sheet       the sheet as a widget
//   studio_keyboard    the keys, the menus, the pointer of the keyboard
//   studio_panels      what the pebbles open
//   studio_galets      the pebbles, which show all of it
//
// A part names after « on » those below it that it uses, and nothing else is
// within its reach: the compiler holds the border. What it needs of a part
// above is declared at its head.
part of 'main.dart';

bool _isPen(PointerDeviceKind? kind) =>
    kind == PointerDeviceKind.stylus ||
    kind == PointerDeviceKind.invertedStylus;

const _keyPointerId = 0x4b4559;

abstract class _StudioCore extends _StudioDocuments
    with WidgetsBindingObserver {
  // --- What this part asks of the others ---------------------------------

  /// Chooses the element at [index], or none.
  void _setSelection(int? index);

  /// The drawing changed: what the pot had read of it is no longer true.
  void _changedUnderThePot();

  /// Gives up the gesture in progress; nothing of it is kept.
  void _cancelDraft();

  /// The studio itself, under its menus and its keys.
  Widget _studio(BuildContext context);

  // -------------------------------------------------------------------------

  @override
  bool get _drawing => _pointer != null;

  @override
  void _leaveSheet() {
    _sheetImages.changed();
    _view = null;
    _panning = false;
    _spaceHeld = false;
    _shapeAnchor = null;
    _setSelection(null);
  }

  final _focus = FocusNode(debugLabel: 'Atelier Color');
  final _canvasRepaint = ValueNotifier<int>(0);

  /// The drawing of the sheet kept as images between frames (F-01).
  final _sheetImages = SheetImages();

  /// The painter of the sheet was last made while the view moved: the end
  /// of the gesture makes it again, and the images with it.
  bool _paintedMoving = false;
  final _viewRebuild = ValueNotifier<int>(0);

  // Each change makes the companion stand up and paint (lib/companion.dart).
  final _companionCue = ValueNotifier<int>(0);

  /// The companion answers what the child just did, when the options say
  /// it may.
  @override
  void _react() {
    if (_options.companionReacts) _companionCue.value++;
  }

  late final _ownStamps = widget.ownStamps ?? OwnStamps.memory();
  late final _recentColors = RecentPaintColors(
    initial: widget.keptColours?.colours ?? const [],
  );
  ViewTransform? _view;
  bool _panning = false;
  bool _spaceHeld = false;
  int? _panPointer;
  int? _trackpadPointer;
  PaintColorTarget _colorTarget = PaintColorTarget.stroke;
  int _fillColor = galetStartColour;
  late final AppLifecycleListener _lifecycle;

  /// What is being drawn, read by the painter of the sheet at every frame:
  /// a press and the moves of the pointer change it and paint the sheet
  /// again, without building the studio again (F-03 of the retrospective of
  /// October 2026).
  final _drafting = SheetDraft();

  /// The kind of the last pointer that pressed on the sheet, which is the
  /// one that holds it while [_pointer] is set: a pen takes the trait over
  /// from a finger, which was a hand resting on the screen (D-08).
  PointerDeviceKind? _drawingKind;
  int? _pointer;
  // A click with a shape tool posed where the shape starts: the next click,
  // or the end of the next drag, says where it ends.
  ShapeAnchor? _shapeAnchor;
  // « Dessiner sans tenir le bouton » : a click began a gesture that goes on
  // with the pointer, no button held, until the next click.
  _Latch? _latch;
  StudioTool _tool = StudioTool.brush;
  bool get _choosing => _tool == StudioTool.select;
  // The pipette waits for a click on the sheet; the tool stays what it was.
  bool _picking = false;
  // How many guarded dialogs are open: the guard falls with the last one.
  int _guardedDialogs = 0;
  // The panels are put away to leave the whole window to the sheet.
  bool _bigSheet = false;
  // A tool that travels over the sheet is heard when it touches it, then
  // while it moves (Color 1.3): gesture_sounds.dart.
  late final _gesture = GestureSounds(_sound);
  bool _filled = false;
  late final _seeds = debugMarkSeeds?.call() ?? math.Random();

  /// The idea of « Une idée ? » that the child kept, and how many times the
  /// drawing was saved by then (drawing_ideas.dart).
  DrawingIdea? _keptIdea;
  int _ideaSaves = 0;
  int _color = galetStartColour;
  set _draftColor(int rgb) => _drafting.rgb = rgb;
  double _width = 12;
  double get _draftWidth => _drafting.width;
  set _draftWidth(double width) => _drafting.width = width;

  /// What the line under the sheet says, with its own listenable: a sentence
  /// that changes alone, as when a copy of recovery has been written, does
  /// not build the studio again (F-03).
  final _statusLine = ValueNotifier<String>(
    tr('Recherche d’un dessin à reprendre…'),
  );
  // How the line is said, to say it again when the language changes: a
  // sentence of before stays in the language chosen in the options. Its
  // values are taken when it is said first.
  String Function() _statusSaid = () =>
      tr('Recherche d’un dessin à reprendre…');
  @override
  set _status(String Function() said) {
    _statusSaid = said;
    _statusLine.value = said();
  }

  void _sayStatusAgain() => _statusLine.value = _statusSaid();
  // The options of the adult; a studio that was given none keeps its own,
  // with the defaults, for as long as it lives.
  late final StudioOptionsStore _optionsStore =
      widget.options ?? StudioOptionsStore.memory();
  @override
  StudioOptions get _options => _optionsStore.value;

  // The universe the studio wears (Color 1.2): its look, and its decor
  // around the sheet. See universe.dart, decor.dart and decor_view.dart.

  /// The universe the options name; the first one when they name none.
  Universe get _universe => UniverseCatalog.instance.named(_options.universe);

  /// The panel that is open; for the shades, the swatch they belong to and
  /// the button they open beside.
  _GaletPanel? _galetPanel;

  /// The form of the pebbles and the colours of their line, as the window
  /// was last laid out.
  GaletsForm _galetsForm = GaletsForm.line;

  @override
  void initState() {
    super.initState();
    _recoveryScheduler = RecoveryScheduler(
      writeLatest: _writeRecovery,
      delayFor: _recoveryDelay,
      onError: (error, stack) => FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Color recovery',
        ),
      ),
    );
    try {
      _document = RustDocument();
      _saveState = DocumentSaveState(
        undoCount: _document!.undoCount,
        redoCount: _document!.redoCount,
        initiallyClean: true,
      );
    } catch (error) {
      _startupError = StudioProblem.fromError(
        error,
        message: tr('Color n’a pas pu démarrer.'),
      );
    }
    _recentColors.addListener(
      () => widget.keptColours?.keep(_recentColors.colors),
    );
    _optionsStore.addListener(_optionsChanged);
    appLanguage.addListener(_sayStatusAgain);
    // The language of the options: main() set it before the first frame;
    // another store, in a test, sets it after this one.
    if (appLanguage.value != languageOf(_options.language)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) appLanguage.value = languageOf(_options.language);
      });
    }
    // The universe of the options: the application dressed the studio
    // before it built it; a studio built alone, in a test, dresses itself
    // after its first frame. The companion wears its hat from the first.
    wornUniverse = _universe;
    softEffectsMotion = _options.decorMotion != DecorMotion.none;
    if (!identical(studioLook.value, _universe.look)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) wearUniverse(_universe);
      });
    }
    if (_options.simpleControls) _fitSimpleControls();
    if (!_options.tools.contains(_tool)) _tool = StudioTool.brush;
    _lifecycle = AppLifecycleListener(
      onExitRequested: _requestExit,
      onHide: () {
        // Out of sight the graphics processor may go: the images of the
        // sheet are made again when it is seen.
        _sheetImages.drop();
        _keepWhenHidden();
      },
      onPause: _keepWhenHidden,
    );
    WidgetsBinding.instance.addObserver(this);
    BakedPictures.waiting.addListener(_paintSheetAgain);
    installNativeExitHandler(
      () => _requestExit(finalNativeDecision: true),
      onSessionEnd: _keepForNextStart,
    );
    unawaited(installNativeDiagnostics());
    final start = widget.start;
    if (start != null && _document != null) {
      _startReady(start);
    } else {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _initializeRecovery(),
      );
    }
  }

  // The studio is shown: the image of the sheet is made now, so that the
  // first trait of the child does not wait for it.
  void _paintSheetAgain() => _canvasRepaint.value++;

  /// The device changed its languages while Color runs: with « Celle de
  /// l'appareil », Color speaks the new one at once, without a restart.
  @override
  void didChangeLocales(List<Locale>? locales) {
    if (!mounted) return;
    appLanguage.value = languageOf(_options.language);
  }

  /// The system runs short of memory: the images of the sheet go, and are
  /// made again when the sheet is next painted.
  @override
  void didHaveMemoryPressure() {
    _sheetImages.drop();
    _canvasRepaint.value++;
  }

  @override
  void dispose() {
    _optionsStore.removeListener(_optionsChanged);
    appLanguage.removeListener(_sayStatusAgain);
    if (widget.options == null) _optionsStore.dispose();
    _gesture.dispose();
    _savedTimer?.cancel();
    _adoptTimer?.cancel();
    _requestTimer?.cancel();
    unawaited(_requests?.cancel());
    _albumChanges.dispose();
    _noticeTimer?.cancel();
    _drafting.forgetLive();
    _hint.dispose();
    _recoveryScheduler.dispose();
    clearNativeExitHandler();
    clearNativeDiagnostics();
    _lifecycle.dispose();
    WidgetsBinding.instance.removeObserver(this);
    BakedPictures.waiting.removeListener(_paintSheetAgain);
    _focus.dispose();
    _canvasRepaint.dispose();
    _sheetImages.dispose();
    _viewRebuild.dispose();
    _companionCue.dispose();
    _recentColors.dispose();
    _statusLine.dispose();
    _saveState?.retire();
    _document?.dispose();
    _backgroundImage?.dispose();
    super.dispose();
  }

  // The adult changed an option: what is no longer offered is put away, so
  // that nothing stays in a state its controls can no longer leave.
  void _optionsChanged() {
    if (!mounted) return;
    final options = _options;
    softEffectsMotion = options.decorMotion != DecorMotion.none;
    appLanguage.value = languageOf(options.language);
    // The universe may be another: the studio wears it at once.
    wearUniverse(_universe);
    if (!options.tools.contains(_tool)) _cancelDraft();
    setState(() {
      if (!options.tools.contains(_tool)) {
        _setSelection(null);
        _tool = StudioTool.brush;
        _colorTarget = PaintColorTarget.stroke;
      }
      if (options.simpleControls) _fitSimpleControls();
      if (!options.viewControls) {
        _panning = false;
        _spaceHeld = false;
        _bigSheet = false;
        // Nothing would bring a zoomed sheet back: it is shown whole.
        if (_pointer == null) _view = _view?.resetToFit();
      }
    });
  }

  // The few colours and the three sizes of the simplest interface: the
  // current choices become the nearest of them, so that what is drawn is
  // what a button shows as chosen. Also at start-up, when that interface is
  // the one the options already ask for.
  void _fitSimpleControls() {
    _picking = false;
    if (!simplePaintColors.any((entry) => entry.rgb == _color)) {
      _color = nearestSimplePaintColor(_color);
    }
    _width = _width <= 9
        ? 6
        : _width <= 21
        ? 14
        : 30;
  }

  /// One of the small sounds, when the options want them.
  @override
  void _sound(StudioSound sound) {
    if (_options.sounds) widget.sounds.play(sound);
  }

  void _refreshAfterMutation({
    _HistoryChange change = _HistoryChange.edit,
    Rect? rubbed,
  }) {
    _sheetImages.changed(rubbed: rubbed);
    // Keep monotonic work invalidation independent from the reversible save point.
    _documentRevision++;
    _changedUnderThePot();
    final document = _document!;
    final state = _saveState!;
    switch (change) {
      case _HistoryChange.edit:
        state.editSucceeded(
          undoCount: document.undoCount,
          redoCount: document.redoCount,
        );
      case _HistoryChange.undo:
        state.undoSucceeded(
          undoCount: document.undoCount,
          redoCount: document.redoCount,
        );
      case _HistoryChange.redo:
        state.redoSucceeded(
          undoCount: document.undoCount,
          redoCount: document.redoCount,
        );
      case _HistoryChange.amend:
        state.amendSucceeded(
          undoCount: document.undoCount,
          redoCount: document.redoCount,
        );
    }
    final rendered = {for (final element in _strokes) element.data: element};
    _strokes = List.unmodifiable(
      _document!.strokes.map((data) => rendered[data] ?? RenderedElement(data)),
    );
    _revision++;
    final savedAt = _currentPath;
    _status = _dirty
        ? () => tr(
            'Modifications non enregistrées · préparation de la copie de récupération…',
          )
        : (savedAt == null
              ? () => tr('Nouvelle feuille · récupération locale prête.')
              : () => trf('Projet enregistré : {0}', [savedAt]));
    // A transition to clean must reconcile an older recovery in the same queue.
    _scheduleRecovery();
  }

  @override
  void _error(Object error, {String? message}) {
    if (!mounted) return;
    _showProblem(
      StudioProblem.fromError(
        error,
        message: message ?? tr('Cette action n’a pas pu être terminée.'),
      ),
    );
  }

  // The notice that is shown, in a pebble over the top of the sheet; and
  // what puts it away by itself.
  StudioProblem? _notice;
  Timer? _noticeTimer;

  /// How long a notice stays when nobody closes it. One that has details
  /// for a grown-up stays until it is closed.
  static const _noticeFor = Duration(seconds: 12);

  @override
  void _showProblem(StudioProblem problem) {
    if (!mounted) return;
    _sound(StudioSound.notice);
    // Only the latest notice, never a queue of them.
    _noticeTimer?.cancel();
    _noticeTimer = problem.details != null
        ? null
        : Timer(_noticeFor, _closeNotice);
    setState(() => _notice = problem);
  }

  void _closeNotice() {
    _noticeTimer?.cancel();
    _noticeTimer = null;
    if (_notice == null) return;
    if (mounted) {
      setState(() => _notice = null);
    } else {
      _notice = null;
    }
  }

  // Over the top of the sheet: under the pebbles of the top where there
  // are some, between the rails otherwise. It never covers the line.
  Widget _noticeLayer(BuildContext context, StudioProblem problem) {
    final window = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final rails = _galetsForm == GaletsForm.rails;
    final pebbles = !rails && !_bigSheet && _startupError == null;
    final side = rails
        ? math.max(safe.left, safe.right) + GaletsLayout.railWidth + 26
        : GaletsLayout.side + (_bigSheet ? GaletsLayout.topHeight + 12 : 0);
    return Positioned(
      left: side,
      right: side,
      top:
          safe.top +
          (pebbles
              ? (safe.top > 0 ? 8 : 14) + GaletsLayout.topHeight + 10
              : 10),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(620.0, math.max(160.0, window.width - 2 * side)),
          ),
          child: Spoken(
            text: problem.message,
            child: GaletNotice(
              message: problem.message,
              onClose: _closeNotice,
              onDetails: problem.details == null
                  ? null
                  // A blocked press must not dismiss the notice.
                  : () => _showProblemDetails(problem),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showProblemDetails(StudioProblem problem) async {
    final startupWithoutDocument = _startupError != null && _document == null;
    if (!mounted ||
        (_busy && !startupWithoutDocument) ||
        _confirmationOpen ||
        _pointer != null ||
        _panPointer != null ||
        _trackpadPointer != null) {
      return;
    }
    _closeNotice();
    // No drawing mutation, finishing gesture, IO or retry belongs to this view.
    setState(() => _confirmationOpen = true);
    try {
      await showDialog<void>(
        context: context,
        builder: (_) => FitDialog(child: StudioProblemDialog(problem: problem)),
      );
    } finally {
      if (mounted) {
        setState(() => _confirmationOpen = false);
      } else {
        _confirmationOpen = false;
      }
    }
  }

  // « La pointe » and the preview before a tool acts (Color 1.2).

  /// What the layer over the sheet shows: the pointer of the tool in hand,
  /// and what a press would do where it is. See sheet_hint.dart.
  final _hint = SheetHint();

  @override
  bool get _dialogAllowed =>
      mounted &&
      !_busy &&
      !_confirmationOpen &&
      _document != null &&
      _pointer == null &&
      _panPointer == null &&
      _trackpadPointer == null;

  // The end of an operation that held the studio: the keys of the sheet
  // (tools, arrows, Suppr) answer again at once, without a click on it,
  // wherever the focus was when the operation was asked for.
  @override
  void _releaseBusy() {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _busyLabel = null;
    });
    _focus.requestFocus();
  }

  // Runs one modal dialog under the same guard as the other studio dialogs:
  // menu commands, gestures and exits are refused while it is open.
  @override
  Future<T?> _guardedDialog<T>(Future<T?> Function() show) async {
    _guardedDialogs++;
    setState(() => _confirmationOpen = true);
    try {
      return await show();
    } finally {
      // Should two of them ever be open, the guard falls with the last.
      _guardedDialogs--;
      if (_guardedDialogs == 0) {
        if (mounted) {
          setState(() => _confirmationOpen = false);
          _focus.requestFocus();
        } else {
          _confirmationOpen = false;
        }
      }
    }
  }

  /// Reports every native command made since [before] undo steps, one by one:
  /// the save state follows the history a single step at a time.
  void _refreshAfterEdits(int before) {
    final document = _document!;
    for (var step = before + 1; step < document.undoCount; step++) {
      _saveState!.editSucceeded(undoCount: step, redoCount: 0);
    }
    if (document.undoCount > before) _refreshAfterMutation();
  }

  // Annuler has something to take back: a step of the drawing, or the first
  // click of a shape made of two.
  bool get _canUndo => !_busy && (_document!.canUndo || _shapeAnchor != null);

  void _history(bool redo) {
    recordNativeDiagnostics(redo ? 'redo-request' : 'undo-request');
    if (_busy || _confirmationOpen || _document == null) return;
    // What a click began is kept first: Annuler then takes that back, and
    // not the step before it.
    _settleLatch();
    final waiting = _shapeAnchor;
    if (!redo && waiting != null) {
      // The click that waits for the end of a shape is the last thing done,
      // though not yet a step of the drawing: Annuler takes it back, alone,
      // with the second click if it is being made.
      _cancelDraft();
      return;
    }
    _cancelDraft();
    // Rétablir brings a step of the drawing back: a first click that waits
    // has nothing to do with it, and goes on waiting.
    if (waiting != null) {
      _shapeAnchor = waiting
        ..end = null
        ..rawEnd = null;
    }
    _setSelection(null);
    try {
      if (redo ? _document!.redo() : _document!.undo()) {
        // A layer hidden again by this step no longer receives the drawing.
        _followVisibleLayer(_document!);
        setState(
          () => _refreshAfterMutation(
            change: redo ? _HistoryChange.redo : _HistoryChange.undo,
          ),
        );
        recordNativeDiagnostics(redo ? 'redo-applied' : 'undo-applied');
        _sound(redo ? StudioSound.redo : StudioSound.undo);
      }
    } catch (error) {
      _error(error);
    }
  }

  /// The pointer of the keyboard or the gamepad (Color 1.1): where it is on
  /// the sheet, in pixels of its frame.
  Offset? _keyPointerAt;

  /// Whether it holds something: a trait, an element, the sheet. A press
  /// that did all it had to do at once — the paint pot, the pipette — or a
  /// trait that Échap, a tool or a dialog ended holds nothing: the next
  /// press is then a new one, and not the end of the last.
  bool get _keyDown =>
      _pointer == _keyPointerId || _panPointer == _keyPointerId;
  DocumentViewport? _keyViewport;
  Size? _keySheetSize;

  @override
  Widget build(BuildContext context) => PopScope(
    // The « retour » of Android does not close the studio: what a child
    // presses by chance there must not end the drawing.
    canPop: !touchFirst,
    child: _studio(context),
  );

  void _closeGaletPanel() {
    if (_galetPanel == null || !mounted) return;
    setState(() => _galetPanel = null);
    _focus.requestFocus();
  }
}

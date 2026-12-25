// SPDX-License-Identifier: MIT
// The universe around the sheet: which one the studio wears, and the card
// that names a thing of its decor.
part of 'main.dart';

mixin _StudioDecor on _StudioCore {
  // The adult may have changed the universe, or put the names away.
  @override
  void _optionsChanged() {
    if (mounted && (!_options.decorNames || _shownName.value != null)) {
      _closeName();
    }
    super._optionsChanged();
  }

  @override
  void dispose() {
    _nameTimer?.cancel();
    _asking.dispose();
    _shownName.dispose();
    _stageCursor.dispose();
    _besideCursor.dispose();
    _decorClock.dispose();
    super.dispose();
  }

  /// The child may change it: more than one to choose from, and no adult
  /// fixed one.
  bool get _choosesUniverse =>
      !_options.universeFixed && UniverseCatalog.instance.hasChoice;

  /// The decor as the frame of the sheet shows it; null without a decor.
  DecorPainting? _decorPainting;

  /// The thing of the decor whose card is open.
  final _shownName = ValueNotifier<DecorName?>(null);
  Timer? _nameTimer;
  late final _asking = DecorAsking(onAsk: _showName);

  /// The pointer of the system in the frame of the sheet: none on the
  /// sheet, where « la pointe » is drawn; an arrow beside it, over a decor,
  /// and the arrow that asks over what has a name.
  final _stageCursor = ValueNotifier<MouseCursor>(SystemMouseCursors.none);

  /// Whether the names of the decor can be asked for now.
  bool get _namesOffered =>
      _options.decorNames && (_decorPainting?.layout.pieces ?? false);

  void _showName(DecorName name) {
    if (!mounted || !_namesOffered || _busy || _confirmationOpen) return;
    _nameTimer?.cancel();
    _shownName.value = name;
    _nameTimer = Timer(DecorNameLayer.shownFor, _closeName);
  }

  void _closeName() {
    _nameTimer?.cancel();
    _nameTimer = null;
    _shownName.value = null;
  }

  // The next named thing of the decor, from left to right, for the
  // keyboard: F2 goes on, Maj + F2 back.
  void _nextName(int step) {
    final painting = _decorPainting;
    if (painting == null || !_namesOffered || _busy || _confirmationOpen) {
      return;
    }
    final next = nextDecorName(painting, _shownName.value, step);
    if (next != null) _showName(next);
  }

  // A pointer is at [at] in the frame of the sheet: beside the sheet, over
  // a decor, the pointer of the system shows, and « la pointe » of the
  // tool is not drawn — it is for the sheet.
  void _pointerOverDecor(Offset at, {required bool mouse}) {
    final viewport = _keyViewport;
    final painting = _decorPainting;
    final beside =
        painting != null &&
        painting.layout.pieces &&
        viewport != null &&
        !viewport.contains(at.dx, at.dy);
    _stageCursor.value = !beside
        ? SystemMouseCursors.none
        : _options.decorNames && painting.nameAt(at + _stageOrigin) != null
        ? SystemMouseCursors.help
        : SystemMouseCursors.basic;
    if (beside && mouse) _hint.mouseAt = null;
  }

  // A pointer came down in the frame of the sheet: beside the sheet, it
  // may be asking the name of something. Nothing is taken from the tool.
  void _decorDown(PointerDownEvent event) {
    final viewport = _keyViewport;
    if (viewport == null) return;
    final at = event.localPosition;
    _decorPressed(
      event,
      at + _stageOrigin,
      beside: !viewport.contains(at.dx, at.dy),
    );
  }

  // A pointer came down at [at] of the frame of the decor; [beside]: not
  // on the sheet.
  void _decorPressed(
    PointerDownEvent event,
    Offset at, {
    required bool beside,
  }) {
    final painting = _decorPainting;
    if (painting == null) return;
    final asks =
        _namesOffered &&
        !_busy &&
        !_confirmationOpen &&
        !_panning &&
        !_spaceHeld &&
        (event.buttons & kPrimaryButton) != 0 &&
        beside;
    final under = asks ? painting.nameAt(at) : null;
    // A press anywhere else puts the open card away.
    if (_shownName.value != null && !identical(under, _shownName.value)) {
      _closeName();
    }
    _asking.down(at, event.timeStamp, under);
  }

  /// Where the stage of the sheet begins in the frame of the decor: at its
  /// corner in the studio of before, where the stage is that frame; lower
  /// in the studio of the pebbles, where the decor has the whole window.
  Offset _stageOrigin = Offset.zero;

  /// The pointer of the system over the decor where the stage is not: an
  /// arrow, and the arrow that asks over what has a name.
  final _besideCursor = ValueNotifier<MouseCursor>(SystemMouseCursors.basic);
  // Ticks when the decor of the pebbles looks at the clock again: the
  // ground under the line is tinted as the room is.
  final _decorClock = ValueNotifier<int>(0);

  /// « Univers » : the child chooses how the workshop is dressed, or looks
  /// at a decor on the whole screen. The drawing is not touched.
  Future<void> _openUniverses() async {
    _settleLatch();
    if (!_dialogAllowed || !_choosesUniverse) return;
    _finishStroke();
    _closeName();
    final chosen = await _guardedDialog<UniverseChoice>(
      () => showUniverseDialog(
        context,
        catalog: UniverseCatalog.instance,
        current: _universe,
        watch: _options.decorWatch,
        now: widget.clock,
      ),
    );
    if (!mounted || chosen == null) return;
    if (chosen.watch) {
      await _watchDecor(chosen.universe);
      return;
    }
    await _optionsStore.change(
      _options.copyWith(universe: chosen.universe.key),
    );
  }

  /// « Regarder » : the decor of [universe] on the whole screen, until the
  /// child comes back to the drawing (decor_gaze.dart). Nothing of the
  /// studio changes: neither the drawing nor the universe it wears.
  Future<void> _watchDecor(Universe universe) async {
    if (!mounted || universe.decor == null || !_options.decorWatch) return;
    await _guardedDialog<void>(
      () => showDecorGaze(
        context,
        universe: universe,
        motion: _options.decorMotion,
        names: _options.decorNames,
        now: widget.clock,
      ),
    );
  }
}

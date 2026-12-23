// SPDX-License-Identifier: MIT
// The keys of the studio: its shortcuts and those of the menus, a number for
// each tool, and the pointer that the arrows, a gamepad or the switches lead
// on the sheet (Color 1.1).
part of 'main.dart';

mixin _StudioKeyboard
    on
        _StudioCore,
        _StudioDecor,
        _StudioSelection,
        _StudioTools,
        _StudioPot,
        _StudioHint,
        _StudioGestures,
        _StudioWindows,
        _StudioSheet {
  // --- What this part asks of the others ---------------------------------

  /// The pebbles and the sheet between them.
  Widget _galetsBody(BuildContext context);

  // -------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    sheetPilot = _pilot;
  }

  @override
  void dispose() {
    if (identical(sheetPilot, _pilot)) sheetPilot = null;
    super.dispose();
  }

  static const _digitKeys = [
    PhysicalKeyboardKey.digit1,
    PhysicalKeyboardKey.digit2,
    PhysicalKeyboardKey.digit3,
    PhysicalKeyboardKey.digit4,
    PhysicalKeyboardKey.digit5,
    PhysicalKeyboardKey.digit6,
    PhysicalKeyboardKey.digit7,
    PhysicalKeyboardKey.digit8,
    PhysicalKeyboardKey.digit9,
  ];
  static const _numpadKeys = [
    LogicalKeyboardKey.numpad1,
    LogicalKeyboardKey.numpad2,
    LogicalKeyboardKey.numpad3,
    LogicalKeyboardKey.numpad4,
    LogicalKeyboardKey.numpad5,
    LogicalKeyboardKey.numpad6,
    LogicalKeyboardKey.numpad7,
    LogicalKeyboardKey.numpad8,
    LogicalKeyboardKey.numpad9,
  ];

  /// The tool of a number key, alone: 1 is the first tool of the bar. The
  /// top row is read by position, so that a French keyboard needs no Maj.
  StudioTool? _toolForKey(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return null;
    }
    var number = _digitKeys.indexOf(event.physicalKey);
    if (number < 0) number = _numpadKeys.indexOf(event.logicalKey);
    // The numbers follow the bar as the options show it.
    final groups = _options.groups;
    return number >= 0 && number < groups.length
        ? _toolOfGroup(groups[number])
        : null;
  }

  // The keys that are held with others and ask for nothing by themselves.
  static final _modifierKeys = {
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.fn,
  };
  final _keyClock = Stopwatch()..start();
  late final _pilot = _StudioPilot(this);

  /// The arrows move the pointer, ten pixels at a time or two with Maj;
  /// Entrée, or the button A of a gamepad, presses it, and again releases
  /// it. True when the key was the pointer's.
  bool _keyPointerKey(KeyEvent event) {
    final viewport = _keyViewport;
    final size = _keySheetSize;
    if (viewport == null || size == null) return false;
    final key = event.logicalKey;
    final press =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.gameButtonA;
    final direction = switch (key) {
      LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
      LogicalKeyboardKey.arrowRight => const Offset(1, 0),
      LogicalKeyboardKey.arrowUp => const Offset(0, -1),
      LogicalKeyboardKey.arrowDown => const Offset(0, 1),
      _ => null,
    };
    if (direction == null && !press) return false;
    if (event is KeyUpEvent) return true;
    if (press) {
      if (event is! KeyRepeatEvent) _keyPress();
      return true;
    }
    final at = _keyPointerAt ?? size.center(Offset.zero);
    final distance = HardwareKeyboard.instance.isShiftPressed ? 2.0 : 10.0;
    _keyLead(
      Offset(
        (at.dx + direction!.dx * distance).clamp(0, size.width),
        (at.dy + direction.dy * distance).clamp(0, size.height),
      ),
    );
    return true;
  }

  /// Presses the pointer of the keyboard or of the switches where it is, or
  /// releases it.
  void _keyPress() {
    final viewport = _keyViewport;
    final size = _keySheetSize;
    if (viewport == null || size == null) return;
    final at = _keyPointerAt ?? size.center(Offset.zero);
    final time = _keyClock.elapsed;
    // What the tool would do is shown where this pointer is (Color 1.2).
    _hintByKey = true;
    _hintByFinger = false;
    _hintAt = at;
    if (!_keyDown) {
      _pointerDown(
        PointerDownEvent(
          pointer: _keyPointerId,
          position: at,
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryButton,
          timeStamp: time,
        ),
        viewport,
      );
    } else {
      _pointerUp(
        PointerUpEvent(
          pointer: _keyPointerId,
          position: at,
          kind: PointerDeviceKind.mouse,
          timeStamp: time,
        ),
        viewport,
      );
    }
    setState(() => _keyPointerAt = at);
  }

  /// Leads that pointer to [next], in the frame of the sheet.
  void _keyLead(Offset next) {
    final viewport = _keyViewport;
    final size = _keySheetSize;
    if (viewport == null || size == null) return;
    final at = _keyPointerAt ?? size.center(Offset.zero);
    final time = _keyClock.elapsed;
    _hintByKey = true;
    _hintByFinger = false;
    _hintAt = next;
    if (_keyDown) {
      _pointerMove(
        PointerMoveEvent(
          pointer: _keyPointerId,
          position: next,
          delta: next - at,
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryButton,
          timeStamp: time,
        ),
        viewport,
      );
    } else {
      _pointerHover(
        PointerHoverEvent(
          position: next,
          delta: next - at,
          kind: PointerDeviceKind.mouse,
          timeStamp: time,
        ),
        viewport,
      );
    }
    setState(() => _keyPointerAt = next);
  }

  KeyEventResult _shapeModifiers(FocusNode node, KeyEvent event) {
    // The pointer of the keyboard takes its keys before anything else does:
    // the arrows are then its own, not those that nudge the chosen element.
    if (_options.keyboardPointer &&
        !_busy &&
        !_confirmationOpen &&
        _focus.hasFocus &&
        _keyPointerKey(event)) {
      return KeyEventResult.handled;
    }
    // « Dessiner sans tenir le bouton » : a key pressed while a gesture begun
    // with a click goes on first keeps what that gesture made; the command
    // of the key comes after. Échap gives the gesture up instead.
    if (event is KeyDownEvent &&
        _latch != null &&
        event.logicalKey != LogicalKeyboardKey.escape &&
        !_modifierKeys.contains(event.logicalKey)) {
      _endLatch();
    }
    if (event.logicalKey == LogicalKeyboardKey.space &&
        event is KeyUpEvent &&
        _spaceHeld) {
      setState(() => _spaceHeld = false);
    }
    if (event.logicalKey == LogicalKeyboardKey.space &&
        _focus.hasPrimaryFocus &&
        _options.viewControls) {
      if (!_busy && !_confirmationOpen) {
        final held = event is! KeyUpEvent;
        if (held != _spaceHeld) setState(() => _spaceHeld = held);
        return KeyEventResult.handled;
      }
    }
    // A number chooses a tool wherever the focus is in the studio: after the
    // width slider or a button was used too. None of its controls takes
    // numbers for itself; the fields that do live in dialogs, out of here.
    if (event is KeyDownEvent &&
        _focus.hasFocus &&
        !_busy &&
        !_confirmationOpen &&
        _pointer == null &&
        _panPointer == null) {
      final tool = _toolForKey(event);
      if (tool != null) {
        _selectTool(tool);
        return KeyEventResult.handled;
      }
    }
    if ((event.logicalKey == LogicalKeyboardKey.shiftLeft ||
            event.logicalKey == LogicalKeyboardKey.shiftRight) &&
        _draftKind != VectorKind.stroke &&
        _draft.length == 2 &&
        _draftRawEnd != null) {
      _draft[1] = _shapeEndFrom(_draft.first, _draftRawEnd!, _draftKind);
      _revision++;
      _canvasRepaint.value++;
    }
    // The same for the shape that follows the pointer between two clicks.
    final anchor = _shapeAnchor;
    if ((event.logicalKey == LogicalKeyboardKey.shiftLeft ||
            event.logicalKey == LogicalKeyboardKey.shiftRight) &&
        anchor != null &&
        anchor.rawEnd != null &&
        _pointer == null) {
      anchor.end = _shapeEndFrom(anchor.start, anchor.rawEnd!, anchor.kind);
      _canvasRepaint.value++;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget _studio(BuildContext context) {
    debugStudioBuilds++;
    if (_startupError != null) {
      return StudioStartupProblem(
        onDetails: () => _showProblemDetails(_startupError!),
      );
    }
    return EduPaintDesktopMenu(
      onAbout: _showAbout,
      onNew: _busy ? null : _newDrawing,
      onOpen: _busy || !_options.opensFiles ? null : _openProject,
      onImportImage: _busy || !_options.opensFiles ? null : _importImage,
      onSave: _busy ? null : _saveProject,
      onSaveAs: _busy ? null : () => _saveProject(saveAs: true),
      onExportSvg: _busy || !_options.exports ? null : _exportSvg,
      onExportPng:
          _busy ||
              !_options.exports ||
              !canExportDocumentPng(
                width: _document!.width,
                height: _document!.height,
              )
          ? null
          : _exportPng,
      onPrint: _busy || !_options.printing ? null : _printDrawing,
      onOptions: _busy ? null : _openOptions,
      onUniverses: _busy ? null : _openUniverses,
      hasUniverses: _choosesUniverse,
      onReplay: _canReplay ? _showReplay : null,
      onUndo: _canUndo ? () => _history(false) : null,
      onRedo: !_busy && _document!.canRedo ? () => _history(true) : null,
      onDuplicate: _canEditSelection ? _duplicateSelection : null,
      onDelete: _canEditSelection ? _deleteSelection : null,
      onBringToFront: _canBringForward
          ? () => _reorderSelection(_document!.count - 1)
          : null,
      onSendToBack: _canSendBackward ? () => _reorderSelection(0) : null,
      onLayers: _busy || !_options.layers ? null : _openLayers,
      onEditText: _canEditText ? _editSelectedText : null,
      onGrow: _canResizeSelection(_growFactor)
          ? () => _resizeSelection(_growFactor)
          : null,
      onShrink: _canResizeSelection(_shrinkFactor)
          ? () => _resizeSelection(_shrinkFactor)
          : null,
      onHelp: _busy ? null : _showHelp,
      hasGallery: _gallery != null,
      onGallery: _busy ? null : _openGallery,
      // The keys of the menu do not come through the studio's own.
      beforeCommand: _settleLatch,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.f1): _showHelp,
          // The names of the decor, one after the other (Color 1.2).
          const SingleActivator(LogicalKeyboardKey.f2): () => _nextName(1),
          const SingleActivator(LogicalKeyboardKey.f2, shift: true): () =>
              _nextName(-1),
          const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () =>
              _history(false),
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
              _history(false),
          const SingleActivator(
            LogicalKeyboardKey.keyZ,
            meta: true,
            shift: true,
          ): () =>
              _history(true),
          const SingleActivator(
            LogicalKeyboardKey.keyZ,
            control: true,
            shift: true,
          ): () =>
              _history(true),
          const SingleActivator(LogicalKeyboardKey.keyS, meta: true):
              _saveProject,
          const SingleActivator(
            LogicalKeyboardKey.keyS,
            meta: true,
            shift: true,
          ): () =>
              _saveProject(saveAs: true),
          const SingleActivator(LogicalKeyboardKey.keyO, meta: true):
              _openProject,
          const SingleActivator(LogicalKeyboardKey.keyO, control: true):
              _openProject,
          const SingleActivator(LogicalKeyboardKey.keyN, meta: true):
              _newDrawing,
          const SingleActivator(LogicalKeyboardKey.keyN, control: true):
              _newDrawing,
          const SingleActivator(
            LogicalKeyboardKey.keyE,
            meta: true,
            shift: true,
          ): _exportSvg,
          const SingleActivator(
            LogicalKeyboardKey.keyE,
            control: true,
            shift: true,
          ): _exportSvg,
          const SingleActivator(
            LogicalKeyboardKey.keyS,
            control: true,
            shift: true,
          ): () =>
              _saveProject(saveAs: true),
          const SingleActivator(LogicalKeyboardKey.keyS, control: true):
              _saveProject,
          const SingleActivator(LogicalKeyboardKey.keyP, meta: true):
              _printDrawing,
          const SingleActivator(LogicalKeyboardKey.keyP, control: true):
              _printDrawing,
          const SingleActivator(LogicalKeyboardKey.escape): _escape,
          const SingleActivator(LogicalKeyboardKey.delete): _deleteSelection,
          const SingleActivator(LogicalKeyboardKey.backspace): _deleteSelection,
          const SingleActivator(LogicalKeyboardKey.keyD, meta: true):
              _duplicateSelection,
          const SingleActivator(LogicalKeyboardKey.keyD, control: true):
              _duplicateSelection,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _nudgeSelection(const Offset(-1, 0)),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _nudgeSelection(const Offset(1, 0)),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              _nudgeSelection(const Offset(0, -1)),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              _nudgeSelection(const Offset(0, 1)),
          const SingleActivator(
            LogicalKeyboardKey.arrowLeft,
            shift: true,
          ): () =>
              _nudgeSelection(const Offset(-10, 0)),
          const SingleActivator(
            LogicalKeyboardKey.arrowRight,
            shift: true,
          ): () =>
              _nudgeSelection(const Offset(10, 0)),
          const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true): () =>
              _nudgeSelection(const Offset(0, -10)),
          const SingleActivator(
            LogicalKeyboardKey.arrowDown,
            shift: true,
          ): () =>
              _nudgeSelection(const Offset(0, 10)),
        },
        child: Focus(
          focusNode: _focus,
          onKeyEvent: _shapeModifiers,
          onFocusChange: (focused) {
            if (!focused && _spaceHeld) setState(() => _spaceHeld = false);
          },
          autofocus: true,
          child: Scaffold(
            // The studio is made of pebbles (Color 1.2), in every window;
            // a notice stands over them.
            body: Stack(
              children: [
                Positioned.fill(child: _galetsBody(context)),
                if (_notice case final notice?) _noticeLayer(context, notice),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

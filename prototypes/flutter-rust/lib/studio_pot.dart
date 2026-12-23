// SPDX-License-Identifier: MIT
// The paint pot: what it touches, the zone that it fills on the paper, and
// the hatching that shows it before the paint flows. Reading the drawing as
// an image takes a moment: what comes back late is compared with the drawing
// of now, and dropped when it is another.
part of 'main.dart';

mixin _StudioPot on _StudioCore, _StudioSelection, _StudioTools {
  @override
  void initState() {
    super.initState();
    widget.countrySigns().then(
      (signs) => _countrySigns = signs,
      onError: (Object _) {},
    );
  }

  /// The images of the pot go too, unless it is reading one (Color 1.4.1).
  @override
  void didHaveMemoryPressure() {
    if (!_pouring) {
      // A preview being made would be painted through an image that goes.
      _pourHintSerial++;
      _forgetInk();
    }
    super.didHaveMemoryPressure();
  }

  @override
  void dispose() {
    _pourHintTimer?.cancel();
    _pourHintSerial++;
    _forgetInk();
    super.dispose();
  }

  // The pot put down keeps no image of the drawing.
  @override
  void _toolChanged(StudioTool tool) {
    _pourHintQuiet = null;
    if (tool != StudioTool.fill) _forgetInk();
  }

  /// How the paint pot pours, and the colour chosen before the current one:
  /// the other end of its gradients.
  PourKind _pourKind = PourKind.plain;

  /// Where the device says it is; null until read, and then the pot closes
  /// no gap.
  CountrySigns? _countrySigns;

  /// The paint pot reads the drawing as an image: a second press waits.
  bool _pouring = false;

  static String get _imageCoversSheet => tr(
    'Une image couvre toute la feuille. Touche un élément pour le colorier.',
  );
  static String get _stampKeepsColours => tr('Ce tampon garde ses couleurs.');

  /// Where the last finger, pen or button was lifted, in the window.
  Offset? _liftedAt;

  /// Pours with the pot, and splashes where it poured when something was
  /// coloured (a soft effect of Color 1.2).
  void _fillWithSplash(DocumentPoint point, double scale, Offset? at) {
    final before = _document?.undoCount;
    // A press while paint is still being poured does nothing: no splash.
    final wasPouring = _pouring;
    _fillAt(point, scale);
    if (at != null &&
        ((!wasPouring && _pouring) || _document?.undoCount != before) &&
        softEffectsHere(context)) {
      showSplash(context, at, Color(0xff000000 | _fillColor));
    }
  }

  /// The paint pot gives the current colour to what it touches: the inside
  /// of a rectangle, an oval or a contour, the colour of any other element;
  /// on the paper, the zone that the lines around close (Color 1.1), or the
  /// sheet itself where no line closes anything.
  ///
  /// On a colouring page it sees through the lines of the page, which keep
  /// their colour: a click on or near a line colours the zone under it. A
  /// zone receives the colour of its inside and nothing else, the one change
  /// that its locked layer accepts.
  void _fillAt(DocumentPoint point, double scale) {
    if (_pouring) return;
    final document = _document!;
    final (:index, :order, :poured) = _potTouch(point, scale);
    if (index == null) {
      if (_backgroundImage != null) {
        _showProblem(StudioProblem.notice(_imageCoversSheet));
        return;
      }
      unawaited(_pour(point, scale, poured));
      return;
    }
    final before = document.undoCount;
    try {
      final object = document.strokes[index];
      if (_keepsOwnColours(object)) {
        // No change that nobody could see, and no step for Annuler.
        _showProblem(StudioProblem.notice(_stampKeepsColours));
        return;
      }
      final fills = object.kind.canFill;
      var target = index;
      if (fills && object.fillRgb == null) {
        // A frame that receives an inside must not hide what it was drawn
        // around: like paint poured inside an outline, the new inside
        // stays in front of what was seen through the frame under the
        // pointer, and goes behind every other element of its layer that
        // its box overlaps. Annuler takes the colour away, then, with one
        // more press that shows nothing, puts the frame back where it was.
        // Such a frame is never one of a page: those of a page that have
        // no inside are its lines, out of the pot's reach.
        final seen = hitTestObjects(
          document.strokes,
          point,
          scale: scale,
          tolerancePixels: precisePixels,
          preparedBounds: _boundsForObject,
          paintOrder: order.sublist(0, order.indexOf(index)),
        );
        final from =
            seen != null && document.strokes[seen].layer == object.layer
            ? seen + 1
            : 0;
        final area = _boundsForObject(index, object);
        for (var other = from; other < index; other++) {
          final behind = document.strokes[other];
          // A zone poured by the pot is paint on the paper: the frame stays
          // in front of it.
          if (behind.layer == object.layer &&
              !behind.look.zone &&
              _boundsForObject(
                other,
                behind,
              ).inflate(behind.outlineRadius).overlaps(area)) {
            document.reorderObject(index, other);
            target = other;
            break;
          }
        }
      }
      final look = fills
          ? _pourKind.lookOf(object.look, _color, _previousColor)
          : object.look;
      final inside = _pourKind.fillOf(_color);
      if (look == object.look) {
        document.setObjectStyle(
          target,
          rgb: fills ? object.rgb : _color,
          width: object.width,
          fillRgb: fills ? inside : null,
        );
      } else {
        // A gradient, or one taken away: the inside and its look together.
        document.setObjectPaint(target, fillRgb: inside, look: look);
      }
    } catch (error) {
      _error(error);
    }
    // Whatever was done before a failure is reported, step by step.
    if (document.undoCount != before) {
      setState(() => _refreshAfterEdits(before));
      _sound(StudioSound.fill);
    }
  }

  /// What the paint pot touches at [point]: the element [index] under it,
  /// null on the paper; [order], what it can colour, bottom first; [poured],
  /// the zones it poured on the active layer. Nothing is changed: the pot
  /// that pours and the preview of what it would colour (Color 1.2) both
  /// ask here.
  ({int? index, List<int> order, Set<int> poured}) _potTouch(
    DocumentPoint point,
    double scale,
  ) {
    final document = _document!;
    // The zones the pot poured on this layer are paper to it: it fills
    // within them or over them.
    final poured = _pouredZones();
    // What the pot can colour, bottom first: everything seen but the lines
    // of a page, whose locked layer keeps them as they are.
    final order = document.lockedLayers.isEmpty && poured.isEmpty
        ? document.paintOrder
        : [
            for (final index in document.paintOrder)
              if (!poured.contains(index) &&
                  (!document.isLockedObject(index) ||
                      document.isPageZone(index)))
                index,
          ];
    // The pot touches what is seen under the pointer, then the frame around
    // it; a neighbour that is only near is not what the child pointed at.
    final index =
        _objectAt(
          point,
          scale,
          tolerancePixels: precisePixels,
          insideShapes: true,
          order: order,
        ) ??
        _zoneAlongLine(point, scale);
    return (index: index, order: order, poured: poured);
  }

  /// The zones that the paint pot poured on the active layer.
  Set<int> _pouredZones() {
    final document = _document!;
    final layer = document.activeLayer;
    return {
      for (final index in document.paintOrder)
        if (document.strokes[index].layer == layer &&
            document.strokes[index].look.zone &&
            !document.isLockedObject(index))
          index,
    };
  }

  /// The pot on the paper, or on a zone it poured before: it finds the zone
  /// that the lines around [point] close, plugging gaps narrower than about
  /// three millimetres where that is allowed, and pours it as a contour of
  /// its own, under the lines, over the zones it overlaps. Where no line
  /// closes anything the sheet takes the colour, as in Color 1.0; the zone
  /// found again changes colour.
  Future<void> _pour(
    DocumentPoint point,
    double viewScale,
    Set<int> poured,
  ) async {
    final document = _document!;
    final found = _potPaperAt(point, viewScale, poured);
    final _PotPaper? paper;
    if (found is Future<_PotPaper?>) {
      // The pot reads the drawing as an image: a moment.
      setState(() => _pouring = true);
      try {
        paper = await found;
      } catch (error) {
        _error(error);
        return;
      } finally {
        _pouring = false;
        if (mounted) setState(() {});
      }
    } else {
      paper = found;
    }
    // Anything done meanwhile won: nothing to pour.
    if (paper == null || !mounted || !identical(_document, document)) return;
    final points = paper.points;
    if (points == null) {
      _pourOver(paper.zone);
      return;
    }
    try {
      final rings = paper.rings!;
      final before = document.undoCount;
      document.addObject(
        VectorKind.contour,
        points,
        rgb: _pourKind.fillOf(_color),
        width: _zoneOutline,
        fillRgb: _pourKind.fillOf(_color),
        look: _pourKind.lookOf(ObjectLook.pouredZone, _color, _previousColor),
        rings: rings.length > 1 ? rings : null,
        quant: 4,
        bottom: paper.above == null,
        above: paper.above,
      );
      setState(() => _refreshAfterEdits(before));
      _sound(StudioSound.fill);
    } catch (error) {
      _error(error);
    }
  }

  /// What the pot would do on the paper at [point], or on a zone it poured
  /// before: null when it would do nothing — on the edge of a line —, or
  /// when the drawing changed while it was read. At once where no image of
  /// the drawing is needed; nothing is changed either way.
  FutureOr<_PotPaper?> _potPaperAt(
    DocumentPoint point,
    double viewScale,
    Set<int> poured,
  ) {
    final document = _document!;
    final under = poured.isEmpty
        ? null
        : _objectAt(
            point,
            viewScale,
            tolerancePixels: precisePixels,
            insideShapes: true,
            order: [
              for (final index in document.paintOrder)
                if (poured.contains(index)) index,
            ],
          );
    final ink = [
      for (final index in document.paintOrder)
        if (!poured.contains(index) && !document.isPaperPattern(index)) index,
    ];
    // A colouring page draws its zones itself: beside them is the sheet, as
    // in Color 1.0. One made of a drawing (Color 1.5) has its lines only: the
    // pot finds what they close, as in any drawing.
    if (ink.isEmpty || document.hasPageZones) {
      return _PotPaper.over(under);
    }
    return _potZoneAt(point, viewScale, poured, under, ink);
  }

  Future<_PotPaper?> _potZoneAt(
    DocumentPoint point,
    double viewScale,
    Set<int> poured,
    int? under,
    List<int> ink,
  ) async {
    final document = _document!;
    final revision = _documentRevision;
    final mask = await _inkMask(ink);
    // Anything done meanwhile wins: the drawing the zone was found in is
    // no longer the one shown.
    if (!mounted ||
        !identical(_document, document) ||
        revision != _documentRevision) {
      return null;
    }
    final (x, y) = mask.pixelAt(point);
    // Apart from the interface (Color 1.4): a zone as large as the sheet
    // never stops its frames, nor the pointer that rests over it.
    final zone = await RustDocument.fillZoneApart(
      mask.bytes,
      mask.width,
      mask.height,
      x,
      y,
      potRadius(
        viewScale: viewScale,
        mask: mask,
        closesGaps: potClosesGaps(_countrySigns, DateTime.now()),
      ),
    );
    if (!mounted ||
        !identical(_document, document) ||
        revision != _documentRevision) {
      return null;
    }
    if (zone.onInk || zone.wholeSheet) {
      // On the edge of a line, nothing to pour but what is under it.
      return zone.wholeSheet || under != null ? _PotPaper.over(under) : null;
    }
    final points = zonePointsOnSheet(
      zone,
      mask,
      sheetWidth: document.width,
      sheetHeight: document.height,
    );
    final rings = zone.rings!.toList();
    final pixel = 1 / math.min(mask.scaleX, mask.scaleY);
    if (under != null &&
        isSameZone(
          document.strokes[under],
          points,
          rings,
          tolerance: 2 * pixel + 1,
        )) {
      return _PotPaper.over(under);
    }
    // Over every zone poured before that it overlaps, under the rest.
    final box = shownBounds(
      StrokeData(points, _color, 1, kind: VectorKind.contour),
      includeStroke: false,
    );
    int? above;
    for (final index in poured) {
      if ((above == null || index > above) &&
          _boundsForObject(index, document.strokes[index]).overlaps(box)) {
        above = index;
      }
    }
    return _PotPaper.zone(points, rings, above);
  }

  // The ink of the drawing as the paint pot reads it, kept while the
  // drawing stays what it is: the preview of the pot asks for it each time
  // the pointer rests, and the press that follows finds it made (Color
  // 1.2). By the elements it holds, in their order: the same prepared
  // elements, the same ink. Color 1.4: a zone that the pot pours changes no
  // ink, and keeps the mask — the next press does not read the drawing
  // again; anything else gives other elements, and another mask.
  final _inkMasks = <(List<RenderedElement>, Future<InkMask>)>[];

  /// The most masks kept, the oldest one let go first.
  static const _keptInkMasks = 3;

  Future<InkMask> _inkMask(List<int> indices) {
    final document = _document!;
    final elements = [for (final index in indices) _strokes[index]];
    for (final (kept, mask) in _inkMasks) {
      if (kept.length == elements.length &&
          Iterable<int>.generate(kept.length)
              .every((at) => identical(kept[at], elements[at]))) {
        return mask;
      }
    }
    if (_inkMasks.length >= _keptInkMasks) {
      // The preview may be painted through the image that goes.
      if (_hint.preview is PourPreview) _hint.preview = null;
      _disposeInkMask(_inkMasks.removeAt(0).$2);
    }
    final mask = renderInkMask(
      elements,
      sheetWidth: document.width,
      sheetHeight: document.height,
      keepImage: true,
    );
    _inkMasks.add((elements, mask));
    // A reading that failed is not an answer: the next press reads again
    // (Color 1.4.1). Whoever waits for this one still hears of its failure.
    mask.then<void>(
      (_) {},
      onError: (_) => _inkMasks.removeWhere((kept) => identical(kept.$2, mask)),
    );
    return mask;
  }

  static void _disposeInkMask(Future<InkMask> mask) => unawaited(
    mask.then<void>((mask) => mask.image?.dispose(), onError: (_) {}),
  );

  /// The drawing changed: what the pot showed is no longer what it would
  /// do. The masks stay, known by the elements they hold.
  @override
  void _changedUnderThePot() {
    if (_hint.preview is PourPreview) _hint.preview = null;
  }

  /// Another drawing, or the pot is put down: its images go, and with them
  /// the preview that was painted through one.
  @override
  void _forgetInk() {
    if (_inkMasks.isEmpty) return;
    if (_hint.preview is PourPreview) _hint.preview = null;
    for (final (_, mask) in _inkMasks) {
      _disposeInkMask(mask);
    }
    _inkMasks.clear();
  }

  /// The outline of a poured zone, in its colour: it hides the seam between
  /// the zone and the lines that close it.
  static const _zoneOutline = .5;

  /// The colour of the pot given to the zone [zone] poured before, or to the
  /// sheet when it is null. A gradient on the sheet of a drawing is a zone
  /// of the whole sheet, under everything: the paper has one colour.
  void _pourOver(int? zone) {
    final document = _document!;
    final before = document.undoCount;
    try {
      if (zone == null) {
        if (_pourKind == PourKind.plain || document.hasPageZones) {
          document.setPaperColor(_color);
        } else {
          final (w, h) = (
            document.width.toDouble(),
            document.height.toDouble(),
          );
          document.addObject(
            VectorKind.contour,
            [
              const DocumentPoint(0, 0),
              DocumentPoint(w, 0),
              DocumentPoint(w, h),
              DocumentPoint(0, h),
            ],
            rgb: _pourKind.fillOf(_color),
            width: _zoneOutline,
            fillRgb: _pourKind.fillOf(_color),
            look: _pourKind.lookOf(
              ObjectLook.pouredZone,
              _color,
              _previousColor,
            ),
            quant: 4,
            bottom: true,
          );
        }
      } else {
        final object = document.strokes[zone];
        final look = _pourKind.lookOf(object.look, _color, _previousColor);
        final inside = _pourKind.fillOf(_color);
        if (look == object.look) {
          document.setObjectStyle(
            zone,
            rgb: inside,
            width: object.width,
            fillRgb: inside,
          );
        } else {
          document.setObjectPaint(zone, fillRgb: inside, look: look);
        }
      }
    } catch (error) {
      _error(error);
    }
    if (document.undoCount != before) {
      setState(() => _refreshAfterEdits(before));
      _sound(StudioSound.fill);
    }
  }

  /// The zone of a colouring page drawn by the line of the page under the
  /// pointer, when the pointer is over no zone and nothing drawn: on the
  /// outer half of a thick outline, the pot colours the shape that the line
  /// draws, not the sheet around it. Null when the pointer is on no line of
  /// the page, or on one that no zone follows.
  int? _zoneAlongLine(DocumentPoint point, double scale) {
    final document = _document!;
    if (document.lockedLayers.isEmpty) return null;
    final strokes = document.strokes;
    final lines = <int>[];
    final zones = <int>[];
    for (final index in document.paintOrder) {
      if (!document.isLockedObject(index)) continue;
      (document.isPageZone(index) ? zones : lines).add(index);
    }
    if (lines.isEmpty || zones.isEmpty) return null;
    final line = _objectAt(
      point,
      scale,
      tolerancePixels: precisePixels,
      order: lines,
    );
    if (line == null) return null;
    // The zone whose edge lies under the line, as far as half its width.
    return _objectAt(
      point,
      scale,
      tolerancePixels: precisePixels + strokes[line].width / 2 * scale,
      order: zones,
    );
  }

  /// That pointer is a finger. A finger does not hover: it shows a preview
  /// only of what it is doing — the pot it holds, the eraser it rubs with.
  bool _hintByFinger = false;

  /// A finger or a pen holds the paint pot on the sheet: the part it would
  /// colour is hatched and follows the finger; the paint flows where the
  /// finger is lifted. [_potAt] is where it is, in the frame of the sheet.
  bool _potHeld = false;
  Offset? _potAt;

  /// How long the pointer rests before the pot looks at what it would
  /// colour there: while it travels, nothing is read.
  static const _pourHintRest = Duration(milliseconds: 60);
  Timer? _pourHintTimer;
  int _pourHintSerial = 0;

  /// What the preview of the pot was last asked for: nothing is read again
  /// for the same point of the same drawing in the same colour.
  ({double x, double y, int revision, int rgb, PourKind kind})? _pourHintAsked;

  /// Where the pot has just poured: no preview there, over what the child
  /// has just coloured, until the pointer moves away.
  Offset? _pourHintQuiet;

  void _dropPourHint() {
    _pourHintTimer?.cancel();
    _pourHintTimer = null;
    _pourHintSerial++;
    _pourHintAsked = null;
  }

  /// The preview of the paint pot for the pointer at [at], [point] of the
  /// sheet. What is shown stays while the pointer travels on it; the pot
  /// looks again once the pointer has rested, at once under a finger that
  /// has just come down.
  void _pourHintAt(Offset at, DocumentPoint point, double scale) {
    final quiet = _pourHintQuiet;
    if (quiet != null) {
      if ((at - quiet).distance < 4) {
        _dropPourHint();
        _hint.preview = null;
        return;
      }
      _pourHintQuiet = null;
    }
    final asked = _pourHintAsked;
    final same =
        asked != null &&
        asked.revision == _documentRevision &&
        asked.rgb == _color &&
        asked.kind == _pourKind;
    if (same && asked.x == point.x && asked.y == point.y) return;
    final shown = _hint.preview;
    if (!(same && shown is PourPreview && shown.covers(point))) {
      _hint.preview = null;
    }
    final first = asked == null && _potHeld;
    _pourHintAsked = (
      x: point.x,
      y: point.y,
      revision: _documentRevision,
      rgb: _color,
      kind: _pourKind,
    );
    final serial = ++_pourHintSerial;
    _pourHintTimer?.cancel();
    _pourHintTimer = Timer(
      first ? Duration.zero : _pourHintRest,
      () => unawaited(_showPourHint(serial, point, scale)),
    );
  }

  Future<void> _showPourHint(
    int serial,
    DocumentPoint point,
    double scale,
  ) async {
    _pourHintTimer = null;
    if (!mounted || serial != _pourHintSerial || _document == null) return;
    PourPreview? preview;
    try {
      preview = await _pourPreviewAt(point, scale);
    } catch (_) {
      // Without its preview the pot still pours.
    }
    if (!mounted || serial != _pourHintSerial) return;
    _hint.preview = preview;
  }

  /// More elements than this over what the pot would colour are left out
  /// of its hatching as one picture rather than one by one.
  static const _pourOverMost = 48;

  /// What the pot would colour at [point], found as [_fillAt] finds it;
  /// null where a press would change nothing that can be seen.
  Future<PourPreview?> _pourPreviewAt(DocumentPoint point, double scale) async {
    final document = _document!;
    if (_pouring) return null;
    final plain = _pourKind == PourKind.plain;
    final revision = _documentRevision;
    bool stale() =>
        !mounted ||
        !identical(document, _document) ||
        revision != _documentRevision;
    Future<PourPreview?> onElement(int index) async {
      final object = document.strokes[index];
      if (_keepsOwnColours(object)) return null;
      final fills = object.kind.canFill;
      if (plain &&
          !object.look.hasGradient &&
          (fills ? object.fillRgb : object.rgb) == _color) {
        return null;
      }
      // What is painted after it and lies on it hides a part of it.
      final seen = document.paintOrder;
      final area = _strokes[index].shownBounds.inflate(object.width / 2 + 1);
      final rank = seen.indexOf(index);
      final above = [
        for (final other in rank < 0 ? const <int>[] : seen.skip(rank + 1))
          if (_strokes[other].shownBounds
              .inflate(document.strokes[other].width / 2 + 1)
              .overlaps(area))
            other,
      ];
      ui.Image? ink;
      if (above.length > _pourOverMost) {
        ink = (await _inkMask(above)).image;
        if (stale()) return null;
      }
      return PourPreview.element(
        _strokes[index],
        inside: fills,
        rgb: _color,
        ink: ink,
        over: ink == null
            ? [for (final other in above) _strokes[other]]
            : const [],
      );
    }

    final (:index, order: _, :poured) = _potTouch(point, scale);
    if (index != null) return onElement(index);
    if (_backgroundImage != null) return null;
    final paper = await _potPaperAt(point, scale, poured);
    if (paper == null || stale()) return null;
    final points = paper.points;
    if (points != null) {
      final zone = Path()..fillType = PathFillType.evenOdd;
      var at = 0;
      for (final ring in paper.rings!) {
        zone.moveTo(points[at].x, points[at].y);
        for (var k = 1; k < ring; k++) {
          zone.lineTo(points[at + k].x, points[at + k].y);
        }
        zone.close();
        at += ring;
      }
      // It is poured under the lines that close it, which were just read.
      final mask = await _inkMask([
        for (final index in document.paintOrder)
          if (!poured.contains(index)) index,
      ]);
      if (stale()) return null;
      return PourPreview.zone(zone, rgb: _color, ink: mask.image);
    }
    final zone = paper.zone;
    if (zone != null) return onElement(zone);
    // The paper itself: all of it, but what is drawn on it.
    if (plain && document.paperRgb == _color) return null;
    final seen = document.paintOrder;
    if (seen.isEmpty) return PourPreview.sheet(rgb: _color);
    final mask = await _inkMask(seen);
    if (stale()) return null;
    return PourPreview.sheet(rgb: _color, ink: mask.image);
  }
}

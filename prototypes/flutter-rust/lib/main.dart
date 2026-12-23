// SPDX-License-Identifier: MIT
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;
import 'dart:ui' as ui show Image;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'rust_document.dart';
import 'viewport.dart';
import 'view_transform.dart';
import 'color_palette.dart';
import 'desktop_menu.dart';
import 'project_storage.dart';
import 'recovery_location.dart';
import 'recovery_scheduler.dart';
import 'studio_files.dart';
import 'child_art.dart';
import 'native_exit.dart';
import 'open_requests.dart';
import 'native_diagnostics.dart';
import 'drawing_gesture.dart';
import 'document_renderer.dart';
import 'draft_stroke.dart';
import 'document_exports.dart';
import 'document_save_state.dart';
import 'png_export.dart';
import 'print_render.dart';
import 'selection_geometry.dart';
import 'app_folders.dart';
import 'stroke_input.dart';
import 'sheet_images.dart';
import 'soft_effects.dart';
import 'raster_source.dart';
import 'new_sheet_dialog.dart';
import 'coloring_pages.dart';
import 'studio_problem.dart';
import 'stamp_catalog.dart';
import 'stamp_dialog.dart';
import 'text_dialog.dart';
import 'text_layout.dart';
import 'size_choice.dart';
import 'layers_dialog.dart';
import 'studio_colors.dart';
import 'studio_tool.dart';
import 'tool_variants.dart';
import 'selection_toolbar.dart';
import 'studio_painters.dart';
import 'studio_printer.dart';
import 'export_dialog.dart';
import 'help_dialog.dart';
import 'french.dart';
import 'gallery_dialog.dart';
import 'gallery_storage.dart';
import 'gallery_thumbnail.dart';
import 'studio_questions.dart';
import 'studio_options.dart';
import 'options_dialog.dart';
import 'adult_gate.dart';
import 'gesture_sounds.dart';
import 'studio_sounds.dart';
import 'film_export.dart';
import 'scribble.dart';
import 'voice.dart';
import 'zip_file.dart';
import 'replay_dialog.dart';
import 'device_self_test.dart';
import 'fit_to_screen.dart';
import 'phone_menu.dart';
import 'platform_words.dart';
import 'country_signs.dart';
import 'kept_colours.dart';
import 'own_stamps.dart';
import 'paint_pot.dart';
import 'language.dart';
import 'sheet_hint.dart';
import 'tool_pointer.dart';
import 'decor.dart';
import 'decor_gaze.dart';
import 'decor_motion.dart';
import 'decor_view.dart';
import 'universe.dart';
import 'universe_dialog.dart';
import 'galets.dart';
import 'hands_free.dart';
import 'drawing_ideas.dart';
import 'drawing_to_page.dart';
import 'drawing_to_stamp.dart';
import 'image_choice.dart';
import 'studio_theme.dart';
import 'symmetry.dart';

part 'studio_documents.dart';
part 'studio_galets.dart';
part 'studio_hands.dart';

/// [arguments]: on Windows and Linux, the drawing whose file was opened by a
/// double-click (Color 1.5).
Future<void> main([List<String> arguments = const []]) async {
  WidgetsFlutterBinding.ensureInitialized();
  // A telephone is turned on its side, and the bars of the system give the
  // studio their room.
  await prepareTouchScreen();
  // The builds of trial of the launchers check the device first; a build
  // for the stores has nothing of it.
  if (deviceSelfTest) await runDeviceSelfTest();
  // The options are read before the first frame: a studio set for a small
  // child never shows the whole interface first.
  final options = await StudioOptionsStore.open();
  // And in the language they ask for, from the first frame.
  appLanguage.value = languageOf(options.value.language);
  // And in the universe they name: the first frame wears its colours.
  final universe = UniverseCatalog.instance.named(options.value.universe);
  studioLook.value = universe.look;
  wornUniverse = universe;
  final kept = await KeptColours.open();
  final stamps = await OwnStamps.open();
  runApp(
    EduPaintApp(
      options: options,
      sounds: SystemSounds(),
      voice: SystemVoice(),
      keptColours: kept,
      ownStamps: stamps,
      openRequests: () => systemOpenRequests(arguments),
    ),
  );
}

/// Builds of the studio, for the tests that count them.
@visibleForTesting
int debugStudioBuilds = 0;

/// Where the seeds of the marks of « Magie » come from, in the tests that
/// compare pictures: the same seeds, the same grass. Null draws them at
/// random, as Color does.
@visibleForTesting
math.Random Function()? debugMarkSeeds;

class EduPaintApp extends StatelessWidget {
  const EduPaintApp({
    super.key,
    this.files = const StudioFiles(),
    this.recoveryStorage,
    this.gallery,
    this.printer = printWithSystemPanel,
    this.options,
    this.sounds = const SilentSounds(),
    this.voice = const SilentVoice(),
    this.countrySigns = readCountrySigns,
    this.keptColours,
    this.ownStamps,
    this.clock,
    this.openRequests = systemOpenRequests,
  });
  final StudioFiles files;

  /// The drawings that the system asks Color to open: a double-click in the
  /// Finder, a touch in Files.
  final OpenRequests openRequests;
  final ProjectStorage? recoveryStorage;

  /// The time of the device, for a decor that follows it (Color 1.2): the
  /// clock of the system unless a test gives its own.
  final DateTime Function()? clock;

  /// Where the device says it is: the paint pot closes small gaps only
  /// where that is allowed (lib/country_signs.dart).
  final Future<CountrySigns> Function() countrySigns;

  /// The colours chosen last, kept from one session to the next; without
  /// them the recent colours last as long as the studio.
  final KeptColours? keptColours;

  /// The stamps that the child made (« Mes tampons », Color 1.5); without
  /// them, those it makes last as long as the studio.
  final OwnStamps? ownStamps;

  /// What « Imprimer » asks: by default the print panel of the system.
  final StudioPrinter printer;

  /// The options of the studio and where they are kept. Without them the
  /// studio has the default ones, for as long as it lives.
  final StudioOptionsStore? options;

  /// What plays the sounds; silence unless the application says otherwise.
  final SoundPlayer sounds;

  /// What speaks when « Color parle » is on (Color 1.5); nothing unless the
  /// application says otherwise.
  final SpeakingVoice voice;

  /// The album of saved drawings. When neither this nor [recoveryStorage] is
  /// given, the studio keeps one in Color's own folder; a studio whose
  /// recovery is injected gets no album unless one is injected too.
  final GalleryStorage? gallery;
  @override
  Widget build(BuildContext context) {
    // Dressed before it is built: the first frame wears the universe that
    // the options name (Color 1.2), the first one when they name none.
    studioLook.wearBeforeBuild(
      UniverseCatalog.instance.named(options?.value.universe).look,
    );
    return ListenableBuilder(
      // A change of language builds the studio again, in the new one: its
      // state, the drawing first, is kept. A change of universe does the
      // same for its colours and the shapes of its buttons.
      listenable: Listenable.merge([appLanguage, studioLook]),
      builder: (context, _) => materialApp(appLanguage.value),
    );
  }

  /// The application in [language], as [build] makes it.
  @visibleForTesting
  MaterialApp materialApp(AppLanguage language) => MaterialApp(
    title: 'Color',
    // French, in which Color is written, and English (Color 1.1).
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: [
      for (final language in AppLanguage.values) language.locale,
    ],
    locale: language.locale,
    debugShowCheckedModeBanner: false,
    // On a tablet or a telephone: inside the safe area, and scaled down
    // whole on a screen smaller than the studio needs.
    // Above everything, the ways to lead Color without pressing nor touching
    // (Color 1.5).
    builder: (context, child) {
      final screen = child ?? const SizedBox();
      final fitted = touchFirst ? FitToScreen(child: screen) : screen;
      final options = this.options;
      return options == null
          ? fitted
          : VoiceGuide(
              options: options,
              voice: voice,
              child: HandsFree(options: options, onName: speak, child: fitted),
            );
    },
    navigatorObservers: [voiceObserver],
    // The dialogs and their controls wear the matter of the pebbles, in
    // the look of the moment (studio_theme.dart).
    theme: studioTheme(),
    home: DrawingStudio(
      files: files,
      recoveryStorage: recoveryStorage,
      gallery: gallery,
      printer: printer,
      options: options,
      sounds: sounds,
      countrySigns: countrySigns,
      openRequests: openRequests,
      keptColours: keptColours,
      ownStamps: ownStamps,
      clock: clock,
    ),
  );
}

class DrawingStudio extends StatefulWidget {
  const DrawingStudio({
    super.key,
    required this.files,
    this.recoveryStorage,
    this.gallery,
    this.printer = printWithSystemPanel,
    this.options,
    this.sounds = const SilentSounds(),
    this.countrySigns = readCountrySigns,
    this.keptColours,
    this.ownStamps,
    this.clock,
    this.openRequests = systemOpenRequests,
  });
  final StudioFiles files;

  /// The drawings that the system asks Color to open: a double-click in the
  /// Finder, a touch in Files.
  final OpenRequests openRequests;
  final ProjectStorage? recoveryStorage;
  final GalleryStorage? gallery;

  /// The time of the device for the decor; null for the clock of the system.
  final DateTime Function()? clock;
  final StudioPrinter printer;
  final StudioOptionsStore? options;
  final SoundPlayer sounds;
  final Future<CountrySigns> Function() countrySigns;
  final KeptColours? keptColours;
  final OwnStamps? ownStamps;
  @override
  State<DrawingStudio> createState() => _DrawingStudioState();
}

/// What a native command did to the history: a new step, one undone, one
/// redone, or changes joined to the newest step (the eraser along a gesture).
enum _HistoryChange { edit, undo, redo, amend }

/// What goes on with the pointer while no button is held, between the click
/// that began it and the click that ends it: a trait, the move of the chosen
/// element, or the sheet under the hand.
enum _Latch { stroke, move, pan }

/// What a button of the pebbles opened (Color 1.2, galets.dart): the panel
/// of the drawing, the size, « lequel » — which trait, which stamp, which
/// shape —, or the shades of a colour.
enum _GaletPanel {
  drawing,
  size,
  which,
  shades,

  /// Beside a rail: every tool, with the size and « lequel ».
  drawer,

  /// Beside a rail: the ten colours.
  colours,

  /// The field of every colour, the pipette and the mixing, where an
  /// adult asked for them.
  everyColour,
}

/// What a line of the pebbles holds in the room it is given: whether the
/// tool in hand has its name, which colours, how large its cells.
final class _GaletLinePlan {
  const _GaletLinePlan({
    required this.named,
    required this.palette,
    required this.cell,
    required this.inner,
    required this.nameWidth,
    required this.longest,
    required this.extra,
  });
  final bool named;
  final GaletPalette palette;
  final double cell;

  /// Its width between its two ends.
  final double inner;

  /// The width of the name of the tool in hand, and of the longest name.
  final double nameWidth;
  final double longest;

  /// The colour in hand is not one of the line: it has a place of its own.
  final bool extra;
}

/// What the paint pot does on the paper: it gives its colour to a zone it
/// poured before, or to the sheet ([zone] null), or it pours a new zone,
/// [points] and [rings], over the zone [above] or under everything.
final class _PotPaper {
  const _PotPaper.over(this.zone) : points = null, rings = null, above = null;
  const _PotPaper.zone(
    List<DocumentPoint> this.points,
    List<int> this.rings,
    this.above,
  ) : zone = null;
  final int? zone;
  final List<DocumentPoint>? points;
  final List<int>? rings;
  final int? above;
}

/// The studio but for its files (studio_documents.dart) and its pebbles
/// (studio_galets.dart): the options, the gestures, the tools, the view.
abstract class _StudioCore extends _StudioDocuments
    with WidgetsBindingObserver {
  /// The pebbles and the sheet between them.
  Widget _galetsBody(BuildContext context);

  @override
  bool get _drawing => _pointer != null;

  @override
  void _leaveSheet() {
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
  // The view kept its size during a gesture although its room changed.
  bool _viewWaits = false;
  bool _panning = false;
  bool _spaceHeld = false;
  int? _panPointer;
  Offset? _panLast;
  int? _trackpadPointer;
  double _trackpadScale = 1;
  PaintColorTarget _colorTarget = PaintColorTarget.stroke;
  int _fillColor = galetStartColour;
  late final AppLifecycleListener _lifecycle;

  /// What is being drawn, read by the painter of the sheet at every frame:
  /// a press and the moves of the pointer change it and paint the sheet
  /// again, without building the studio again (F-03 of the retrospective of
  /// October 2026).
  final _drafting = SheetDraft();
  List<DocumentPoint> get _draft => _drafting.points;
  set _draft(List<DocumentPoint> points) {
    _drafting.points = points;
    // A trait that ends lets go what the core kept of it.
    if (points.isEmpty) _drafting.forgetLive();
  }

  DraftStroke? get _draftStroke => _drafting.stroke;
  set _draftStroke(DraftStroke? stroke) => _drafting.stroke = stroke;
  DocumentPoint? _draftRawEnd;

  /// The 1€ filter of a trait drawn with a finger or a pen, whose samples
  /// tremble; null for a mouse or a trackpad, which do not.
  OneEuroFilter? _steady;

  /// The string of « Trait tranquille », for the trait in progress.
  StringStabilizer? _string;

  /// Where the pointer of a filtered trait is, as it is: the trait ends
  /// there, not where its filter was.
  DocumentPoint? _draftSeen;

  /// The kind of the last pointer that pressed on the sheet, which is the
  /// one that holds it while [_pointer] is set: a pen takes the trait over
  /// from a finger, which was a hand resting on the screen (D-08).
  PointerDeviceKind? _drawingKind;

  static bool _isPen(PointerDeviceKind? kind) =>
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;
  int? _pointer;
  // A click with a shape tool posed where the shape starts: the next click,
  // or the end of the next drag, says where it ends.
  ShapeAnchor? _shapeAnchor;
  // The press in progress ends the shape that the anchor started.
  bool _draftFromAnchor = false;
  // Where the press in progress began on the screen and how far the pointer
  // went from there: a click is told from a drag on the screen, where the
  // hand moves, not in the units of the sheet.
  Offset? _pressPosition;
  double _pressTravel = 0;
  bool _pressByTouch = false;
  // The press in progress began on the element that was already chosen.
  bool _pressOnChosen = false;
  // « Dessiner sans tenir le bouton » : a click began a gesture that goes on
  // with the pointer, no button held, until the next click.
  _Latch? _latch;
  // Stands for the pointer of such a gesture: no real pointer has this
  // number, and every guard that asks « is a gesture in progress? » holds.
  static const _latchPointer = -1;
  // Where the hand began to move the sheet, and how far it went since.
  Offset? _panStart;
  double _panTravel = 0;
  // Only a mouse has a pointer that moves without pressing: the press in
  // progress, or the one that took the sheet, was made with one.
  bool _pressByMouse = false;
  bool _panByMouse = false;
  // Where a click has just begun or ended a gesture without a held button,
  // or chosen an element. For a moment, a second press at that place is the
  // same click of a hand that pressed twice: it does nothing.
  Offset? _bounceAt;
  Timer? _bounceTimer;
  static const _bounceTime = Duration(milliseconds: 350);
  static const _bounceReach = 24.0;
  StudioTool _tool = StudioTool.brush;
  bool get _choosing => _tool == StudioTool.select;
  // The pipette waits for a click on the sheet; the tool stays what it was.
  bool _picking = false;
  // How many guarded dialogs are open: the guard falls with the last one.
  int _guardedDialogs = 0;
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
  // The panels are put away to leave the whole window to the sheet.
  bool _bigSheet = false;
  int? _selectedIndex;
  DocumentPoint? _selectionStart;
  Rect? _selectionDragBounds;
  StrokeData? _selectionBoundsObject;
  Rect? _selectionPaintBounds;
  final _selectionOffset = ValueNotifier<Offset>(Offset.zero);
  VectorKind get _draftKind => _drafting.kind;
  set _draftKind(VectorKind kind) => _drafting.kind = kind;
  // A tool that travels over the sheet is heard when it touches it, then
  // while it moves (Color 1.3): gesture_sounds.dart.
  late final _gesture = GestureSounds(_sound);
  // The pencil of a shape is heard once the press has become a drag; a
  // shape heard so is not heard again when it is made.
  bool _shapeHeard = false;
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
  bool _filled = false;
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

  /// How the paint pot pours, and the colour chosen before the current one:
  /// the other end of its gradients.
  PourKind _pourKind = PourKind.plain;
  int _previousColor = 0xffffff;
  late final _seeds = debugMarkSeeds?.call() ?? math.Random();

  /// The idea of « Une idée ? » that the child kept, and how many times the
  /// drawing was saved by then (drawing_ideas.dart).
  DrawingIdea? _keptIdea;
  int _ideaSaves = 0;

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

  // The pressure of a stylus that measures it, 1 to 255; null for a mouse,
  // a finger, or a pen that does not.
  static int? _pressureOf(PointerEvent event) {
    if (!_isPen(event.kind) || !(event.pressureMax > event.pressureMin)) {
      return null;
    }
    final share =
        ((event.pressure - event.pressureMin) /
                (event.pressureMax - event.pressureMin))
            .clamp(0.0, 1.0);
    return (1 + share * 254).round().clamp(1, 255);
  }

  int? get _draftFillRgb => _drafting.fillRgb;
  set _draftFillRgb(int? rgb) => _drafting.fillRgb = rgb;
  int _color = galetStartColour;
  int get _draftColor => _drafting.rgb;
  set _draftColor(int rgb) => _drafting.rgb = rgb;
  double _width = 12;
  double get _draftWidth => _drafting.width;
  set _draftWidth(double width) => _drafting.width = width;

  /// Where the device says it is; null until read, and then the pot closes
  /// no gap.
  CountrySigns? _countrySigns;

  /// The paint pot reads the drawing as an image: a second press waits.
  bool _pouring = false;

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

  /// The panel that is open; for the shades, the swatch they belong to and
  /// the button they open beside.
  _GaletPanel? _galetPanel;
  int _galetFamily = 0;
  GlobalKey? _shadesButton;

  /// The form of the pebbles and the colours of their line, as the window
  /// was last laid out.
  GaletsForm _galetsForm = GaletsForm.line;
  GaletPalette _galetPalette = GaletPalette.whole;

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
    widget.countrySigns().then(
      (signs) => _countrySigns = signs,
      onError: (Object _) {},
    );
    _optionsStore.addListener(_optionsChanged);
    sheetPilot = _pilot;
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
    installNativeExitHandler(
      () => _requestExit(finalNativeDecision: true),
      onSessionEnd: _keepForNextStart,
    );
    unawaited(installNativeDiagnostics());
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeRecovery());
  }

  /// The device changed its languages while Color runs: with « Celle de
  /// l'appareil », Color speaks the new one at once, without a restart.
  @override
  void didChangeLocales(List<Locale>? locales) {
    if (!mounted) return;
    appLanguage.value = languageOf(_options.language);
  }

  /// The system runs short of memory: the images of the sheet go, and are
  /// made again when the sheet is next painted; those of the pot too, unless
  /// it is reading one (Color 1.4.1).
  @override
  void didHaveMemoryPressure() {
    _sheetImages.drop();
    if (!_pouring) {
      // A preview being made would be painted through an image that goes.
      _pourHintSerial++;
      _forgetInk();
    }
    _canvasRepaint.value++;
  }

  @override
  void dispose() {
    if (identical(sheetPilot, _pilot)) sheetPilot = null;
    _optionsStore.removeListener(_optionsChanged);
    appLanguage.removeListener(_sayStatusAgain);
    if (widget.options == null) _optionsStore.dispose();
    _bounceTimer?.cancel();
    _gesture.dispose();
    _savedTimer?.cancel();
    _adoptTimer?.cancel();
    _requestTimer?.cancel();
    unawaited(_requests?.cancel());
    _albumChanges.dispose();
    _noticeTimer?.cancel();
    _nameTimer?.cancel();
    _asking.dispose();
    _shownName.dispose();
    _stageCursor.dispose();
    _besideCursor.dispose();
    _pourHintTimer?.cancel();
    _pourHintSerial++;
    _forgetInk();
    _drafting.forgetLive();
    _hint.dispose();
    _recoveryScheduler.dispose();
    clearNativeExitHandler();
    clearNativeDiagnostics();
    _lifecycle.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _focus.dispose();
    _canvasRepaint.dispose();
    _sheetImages.dispose();
    _viewRebuild.dispose();
    _decorClock.dispose();
    _companionCue.dispose();
    _recentColors.dispose();
    _selectionOffset.dispose();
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
    if (!options.decorNames || _shownName.value != null) _closeName();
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

  void _refreshAfterMutation({_HistoryChange change = _HistoryChange.edit}) {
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
        if (change == _HistoryChange.amend) {
          // The rest of the gesture changes the sheet alone (Color 1.4):
          // it is painted again where the eraser passed, and the studio is
          // built again once, at the end of the gesture (_endRub).
          _refreshAfterMutation(change: change);
          _rubbedQuietly = true;
          _canvasRepaint.value++;
        } else {
          setState(() => _refreshAfterMutation(change: change));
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

  static const _growFactor = 1.25;
  static const _shrinkFactor = 0.8;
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

  // « La pointe » and the preview before a tool acts (Color 1.2).

  /// What the layer over the sheet shows: the pointer of the tool in hand,
  /// and what a press would do where it is. See sheet_hint.dart.
  final _hint = SheetHint();

  /// Where the pointer that the preview follows is, in the frame of the
  /// sheet: the mouse that hovers, the finger on the sheet, the pointer of
  /// the keyboard. Null when none is over the sheet.
  Offset? _hintAt;

  /// The pointer of the keyboard moved last: a mouse that leaves the sheet
  /// does not take its preview away.
  bool _hintByKey = false;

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

  /// The pointer of the tool in hand; null where the pointer of the system
  /// says more: the hand that moves the sheet, the pipette.
  ToolPointer? get _toolPointer =>
      _panning || _spaceHeld || _picking ? null : ToolPointer(_tool, _color);

  /// A real pointer is on the sheet: the preview follows it, and « la
  /// pointe » when it is a mouse.
  void _hintFollows(PointerEvent event) {
    _hintAt = event.localPosition;
    _hintByKey = false;
    _hintByFinger = event.kind == PointerDeviceKind.touch;
    if (event.kind == PointerDeviceKind.mouse) {
      _hint.mouseAt = event.localPosition;
    }
    _pointerOverDecor(
      event.localPosition,
      mouse: event.kind == PointerDeviceKind.mouse,
    );
  }

  /// A finger or a pen left the sheet: nothing is under it any more. A
  /// mouse stays where it is.
  void _hintLifted(PointerEvent event) {
    if (event.kind != PointerDeviceKind.mouse && !_hintByKey) _hintAt = null;
  }

  /// The mouse left the frame of the sheet.
  void _hintLeft() {
    if (!mounted) return;
    _hint.mouseAt = null;
    if (!_hintByKey && !_potHeld) _hintAt = null;
    _refreshHint();
  }

  void _dropPourHint() {
    _pourHintTimer?.cancel();
    _pourHintTimer = null;
    _pourHintSerial++;
    _pourHintAsked = null;
  }

  /// Says again what the layer over the sheet shows: after every move of a
  /// pointer, and at every build of the sheet — the tool, the colour, a
  /// size or the view may have changed. It builds nothing.
  void _refreshHint() {
    if (!mounted) return;
    final viewport = _keyViewport;
    final pointer = _toolPointer;
    _hint
      ..pointer = pointer
      ..keyAt = _options.keyboardPointer || _options.switches != SwitchMode.off
          ? _keyPointerAt
          : null;
    final document = _document;
    if (_tool != StudioTool.fill) _dropPourHint();
    if (viewport == null ||
        document == null ||
        pointer == null ||
        _busy ||
        _confirmationOpen ||
        _viewMoving) {
      _dropPourHint();
      _hint.preview = null;
      return;
    }
    // The text waits for the pointer to be released: its stroke stays where
    // the press began.
    final anchor = _textAnchor;
    if (anchor != null) {
      _hint.preview = _caretAt(anchor);
      return;
    }
    final at = _hintAt;
    if (at == null) {
      _dropPourHint();
      _hint.preview = null;
      return;
    }
    final onSheet = viewport.contains(at.dx, at.dy);
    // Nothing is promised while a gesture goes on: what it makes is seen.
    final idle = _pointer == null && _latch == null && !_hintByFinger;
    switch (_tool) {
      case StudioTool.fill:
        if (onSheet && (idle || _potHeld)) {
          _pourHintAt(at, viewport.point(at.dx, at.dy), viewport.scale);
        } else {
          _dropPourHint();
          _hint.preview = null;
        }
      case StudioTool.eraser:
        _hint.preview = idle || _erasing
            ? EraserPreview(at: at, radius: _eraserPixels)
            : null;
      case StudioTool.select:
        _hint.preview = null;
      case StudioTool.text:
        _hint.preview = onSheet && idle
            ? _caretAt(viewport.point(at.dx, at.dy))
            : null;
      case StudioTool.stamp:
        _hint.preview = onSheet && idle
            ? _stampPreviewAt(viewport.point(at.dx, at.dy))
            : null;
      case StudioTool.brush ||
          StudioTool.magic ||
          StudioTool.magnet ||
          StudioTool.line ||
          StudioTool.rectangle ||
          StudioTool.ellipse ||
          StudioTool.shapes:
        // Between the two clicks of a shape, the shape itself is shown.
        _hint.preview = onSheet && idle && _shapeAnchor == null
            ? _dotAt(at)
            : null;
    }
  }

  // A dot of the size and colour of the trait the tool would begin.
  DotPreview _dotAt(Offset at) {
    final tool = _strokeTool;
    return DotPreview(
      at: at,
      width: _width,
      rgb: _color,
      square: tool == BrushTool.felt,
      opacity: tool == BrushTool.felt ? markerAlpha / 255 : 1,
      // The rainbow and the confetti have colours of their own.
      hollow: tool == BrushTool.rainbow || tool == BrushTool.confetti,
      copies: _tool == StudioTool.magic ? _copies : const [],
    );
  }

  /// The other places where the magic in hand draws the same trait.
  List<SymmetryCopy> get _copies => symmetryOf(
    _magic,
    _document!.width.toDouble(),
    _document!.height.toDouble(),
  );

  // The stroke where the first letter of a text begun at [anchor] would be
  // written, at the size chosen last: the top of its first line, kept on
  // the sheet as the text will be.
  CaretPreview _caretAt(DocumentPoint anchor) {
    final document = _document!;
    final height =
        textSizeFor(_textSize, width: document.width, height: document.height) *
        textFonts[_textFont].lineHeight;
    return CaretPreview(
      top: DocumentPoint(
        anchor.x,
        anchor.y.clamp(0.0, math.max(0.0, document.height - height)).toDouble(),
      ),
      height: height,
      rgb: _color,
    );
  }

  // The stamp a click at [point] would pose: the chosen one, at the chosen
  // size, turned and mirrored as chosen, where [_stampBox] puts it.
  PosedStampPreview? _stampPreviewAt(DocumentPoint point) {
    try {
      final box = _stampBox(point, point);
      return PosedStampPreview(
        RenderedElement(
          StrokeData(
            [box.first, box.second],
            _color,
            1,
            kind: VectorKind.stamp,
            stamp: _stampId,
            look: _stampLook,
          ),
        ),
      );
    } catch (_) {
      // A stamp that cannot be shown is still posed by the click.
      return null;
    }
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

  void _pointerDown(PointerDownEvent event, DocumentViewport viewport) {
    if (_latch != null) {
      // The click that ends what a click began. It does nothing else, and
      // the click that began it, pressed twice, does not end it at once.
      if ((event.buttons & kPrimaryButton) != 0 && !_isBounce(event)) {
        _endLatch();
        _guardBounce(event.localPosition);
      }
      return;
    }
    // A pen that comes down while the hand rests on the screen takes the
    // sheet (D-08): two fingers of the hand that were moving the view stop,
    // and what a finger was doing goes — a trait, a shape, the eraser, a
    // drag — except the first click of a shape, which the pen made.
    if (_isPen(event.kind)) {
      if (_pinching) {
        _pinching = false;
        _endViewGesture();
      }
      if (_pointer != null && _drawingKind == PointerDeviceKind.touch) {
        final anchor = _draftFromAnchor ? _shapeAnchor : null;
        _cancelDraft();
        if (anchor != null) {
          _shapeAnchor = anchor
            ..end = null
            ..rawEnd = null;
        }
      }
    }
    if (_busy ||
        _confirmationOpen ||
        _document == null ||
        _pointer != null ||
        _panPointer != null ||
        _trackpadPointer != null ||
        (event.buttons & (kPrimaryButton | kMiddleMouseButton)) == 0) {
      return;
    }
    // The click that has just ended such a gesture, or chosen an element,
    // pressed twice: no dot, no new trait, and the element is not taken.
    if (_isBounce(event)) return;
    _focus.requestFocus();
    _spaceHeld = HardwareKeyboard.instance.logicalKeysPressed.contains(
      LogicalKeyboardKey.space,
    );
    if (_options.viewControls &&
        (_panning || _spaceHeld || (event.buttons & kMiddleMouseButton) != 0)) {
      _panPointer = event.pointer;
      _panLast = event.localPosition;
      _panStart = event.localPosition;
      _panTravel = 0;
      _panByMouse = event.kind == PointerDeviceKind.mouse;
      return;
    }
    _pressByMouse = event.kind == PointerDeviceKind.mouse;
    _drawingKind = event.kind;
    final onSheet = viewport.contains(
      event.localPosition.dx,
      event.localPosition.dy,
    );
    if (_picking) {
      // Beside the sheet there is no colour to take: the pipette stays
      // ready, and the chosen element stays chosen.
      if (onSheet) {
        _pickColorAt(
          viewport.point(event.localPosition.dx, event.localPosition.dy),
          viewport.scale,
        );
      }
      return;
    }
    if (_tool == StudioTool.eraser) {
      // A glide may start beside the sheet and then cross it.
      setState(() {
        _pointer = event.pointer;
        _erasing = true;
        _eraserLast = event.localPosition;
        _eraserCommitted = false;
        _pressPosition = event.localPosition;
        _pressByTouch = event.kind == PointerDeviceKind.touch;
      });
      // A press erases a dot where it is, and the eraser is heard as it
      // touches the sheet.
      if (onSheet) {
        _gesture.touch(
          SoundVoice.eraser,
          event.localPosition,
          event.timeStamp,
          pressure: _pressureOf(event),
        );
        _rub([
          viewport.point(event.localPosition.dx, event.localPosition.dy),
        ], viewport.scale);
      }
      return;
    }
    if (!onSheet) {
      if (_choosing) setState(() => _setSelection(null));
      return;
    }
    final point = viewport.point(
      event.localPosition.dx,
      event.localPosition.dy,
    );
    if (_tool == StudioTool.fill) {
      if (event.kind == PointerDeviceKind.mouse) {
        // The mouse saw what would be coloured before it clicked.
        _pourHintQuiet = event.localPosition;
        _fillWithSplash(point, viewport.scale, event.position);
        return;
      }
      // A finger or a pen shows it first: the part it would colour is
      // hatched under it, follows it, and takes the paint when it is lifted
      // (Color 1.2).
      _pointer = event.pointer;
      _potHeld = true;
      _potAt = event.localPosition;
      _pressPosition = event.localPosition;
      _pressTravel = 0;
      _pressByTouch = event.kind == PointerDeviceKind.touch;
      return;
    }
    if (_choosing) {
      final found = _objectAt(
        point,
        viewport.scale,
        tolerancePixels: reachPixels(
          touch: event.kind == PointerDeviceKind.touch,
          touchScreen: touchFirst,
        ),
      );
      if (found != null && found != _selectedIndex) _sound(StudioSound.select);
      _pressOnChosen = found != null && found == _selectedIndex;
      _pressPosition = event.localPosition;
      _pressTravel = 0;
      _pressByTouch = event.kind == PointerDeviceKind.touch;
      setState(() {
        final index = found;
        if (index != _selectedIndex) _setSelection(index);
        if (index != null) {
          _pointer = event.pointer;
          _selectionStart = point;
          _selectionDragBounds = _boundsForObject(index, _selectedObject!);
          _selectionOffset.value = Offset.zero;
        }
      });
      return;
    }
    if (!_followVisibleLayer(_document!)) {
      // Nothing drawn now could be seen: say so instead of drawing blind.
      _showProblem(
        StudioProblem.notice(
          _options.layers ? _allLayersHidden : _allLayersHiddenElsewhere,
        ),
      );
      return;
    }
    final kind = _tool.kind;
    if (kind == null) return;
    if (kind == VectorKind.text) {
      // Writing starts when the pointer is released, in its own dialog.
      setState(() {
        _pointer = event.pointer;
        _textAnchor = point;
      });
      return;
    }
    // A shape begun with a click ends where this press is released.
    final anchor = _shapeAnchor?.kind == kind ? _shapeAnchor : null;
    void begin() {
      _pointer = event.pointer;
      _draftKind = kind;
      _draftStamp = _stampId;
      _drafting.stampLook = _stampLook;
      _draftFillRgb = _filled && _tool.drawsFillableShape ? _fillColor : null;
      _pressPosition = event.localPosition;
      _pressTravel = 0;
      _pressByTouch = event.kind == PointerDeviceKind.touch;
      _draftFromAnchor = anchor != null;
      _shapeHeard = false;
      if (anchor != null) {
        anchor
          ..end = null
          ..rawEnd = null;
        _draft = [anchor.start, _shapeEndFrom(anchor.start, point, kind)];
      } else {
        _shapeAnchor = null;
        _draft = kind == VectorKind.stroke ? [point] : [point, point];
      }
      _draftRawEnd = point;
      _draftColor = _color;
      _draftWidth = _width;
      _draftStroke = DraftStroke(_draft.first);
      _draftSeen = null;
      _drafting.resetLook();
      if (kind == VectorKind.stroke) {
        final tool = _strokeTool;
        _drafting.tool = tool;
        _drafting.seed = tool.scatters ? 1 + _seeds.nextInt(1 << 30) : 0;
        if (_tool == StudioTool.magic) _drafting.copies = _copies;
        // The magnet straightens what is drawn: no pressure to keep.
        final pressure = _tool == StudioTool.magnet ? null : _pressureOf(event);
        if (pressure != null) _drafting.pressures = [pressure];
        _markDraft();
      } else if (kind == VectorKind.contour) {
        _drafting.shape = _newShape;
      }
      // A finger trembles, and a pen a little: their samples are smoothed;
      // a mouse is followed as it is.
      _steady =
          kind == VectorKind.stroke &&
              (event.kind == PointerDeviceKind.touch || _isPen(event.kind))
          ? (OneEuroFilter()..filter(
              event.localPosition.dx,
              event.localPosition.dy,
              event.timeStamp,
            ))
          : null;
      _string = kind == VectorKind.stroke && _options.steadyHand
          ? (StringStabilizer()
              ..pull(event.localPosition.dx, event.localPosition.dy))
          : null;
    }

    // Only the sheet changes when a press begins a trait or a shape: it is
    // painted again, and the studio is not built again (F-03). The two
    // clicks of a shape change what the sheet shows of them and what
    // « Annuler » offers: then it is.
    if (anchor != null || _shapeAnchor != null || _draftFromAnchor) {
      setState(() {
        begin();
        _revision++;
      });
    } else {
      begin();
      _canvasRepaint.value++;
    }
    if (kind == VectorKind.stroke) {
      // The magnet draws its shapes with the pencil of the shapes.
      final voice = _tool == StudioTool.magnet
          ? SoundVoice.pencil
          : SoundVoice.of(_drafting.tool);
      _gesture.touch(
        voice,
        event.localPosition,
        event.timeStamp,
        pressure: _pressureOf(event),
        step: _magicStep(voice, viewport.scale),
      );
    }
  }

  /// How far, in logical pixels, the bricks go from one brick heard to the
  /// next — about a brick, two widths of the trait long — and the confetti
  /// from one bubble to the next.
  double _magicStep(SoundVoice voice, double scale) =>
      voice == SoundVoice.confetti
      ? (2.5 * _width * scale).clamp(36.0, 160.0)
      : (2 * _width * scale).clamp(28.0, 140.0);

  // Where a shape that starts at [start] ends when the pointer is at [raw]:
  // Maj straightens a line and squares a rectangle or an oval.
  DocumentPoint _shapeEndFrom(
    DocumentPoint start,
    DocumentPoint raw,
    VectorKind kind,
  ) => shapeEnd(
    start,
    raw,
    kind: kind,
    // A stamp keeps the proportions of its drawing.
    constrain:
        kind == VectorKind.stamp || HardwareKeyboard.instance.isShiftPressed,
    documentWidth: _document!.width.toDouble(),
    documentHeight: _document!.height.toDouble(),
  );

  /// The pointer moves with no button pressed: a shape begun with a click
  /// follows it, to show what the next click would make.
  void _pointerHover(PointerHoverEvent event, DocumentViewport viewport) {
    switch (_latch) {
      case _Latch.pan:
        _panTo(event.localPosition);
        return;
      case _Latch.move:
        _dragSelectionTo(event.localPosition, viewport);
        return;
      case _Latch.stroke:
        _extendDraftTo(
          event.localPosition,
          viewport,
          at: event.timeStamp,
          pressure: _pressureOf(event),
        );
        return;
      case null:
        break;
    }
    final anchor = _shapeAnchor;
    if (anchor == null || _pointer != null) return;
    final position = event.localPosition;
    // Nothing is promised where a click would draw nothing: beside the
    // sheet, while the hand moves the sheet, and on the little circle
    // itself, where a click takes it away.
    if (_busy ||
        _confirmationOpen ||
        _panning ||
        _spaceHeld ||
        !viewport.contains(position.dx, position.dy)) {
      _forgetAnchorEnd();
      return;
    }
    final raw = viewport.point(position.dx, position.dy);
    final away =
        math.sqrt(
          math.pow(raw.x - anchor.start.x, 2) +
              math.pow(raw.y - anchor.start.y, 2),
        ) *
        viewport.scale;
    if (away <= shapeMarkReach(touch: false)) {
      _forgetAnchorEnd();
      return;
    }
    anchor
      ..rawEnd = raw
      ..end = _shapeEndFrom(anchor.start, raw, anchor.kind);
    _canvasRepaint.value++;
  }

  // The pointer left the sheet: the preview of the shape begun with a click
  // goes; its little circle stays.
  void _forgetAnchorEnd() {
    final anchor = _shapeAnchor;
    if (anchor == null || anchor.end == null) return;
    anchor
      ..end = null
      ..rawEnd = null;
    _canvasRepaint.value++;
  }

  // The sheet follows the hand to [position].
  void _panTo(Offset position) {
    final delta = position - _panLast!;
    _panLast = position;
    _changeView(_view!.panBy(delta.dx, delta.dy));
  }

  // The chosen element follows the pointer to [position], inside the sheet.
  void _dragSelectionTo(Offset position, DocumentViewport viewport) {
    final raw = viewport.point(position.dx, position.dy);
    _selectionOffset.value = clampBoundsMovement(
      _selectionDragBounds!,
      Offset(raw.x - _selectionStart!.x, raw.y - _selectionStart!.y),
      pageWidth: _document!.width.toDouble(),
      pageHeight: _document!.height.toDouble(),
    );
    _canvasRepaint.value++;
  }

  // The trait or the shape in progress reaches [position], at the time [at]
  // of the pointer.
  void _extendDraftTo(
    Offset position,
    DocumentViewport viewport, {
    Duration? at,
    int? pressure,
  }) {
    var place = position;
    final steady = _steady;
    if (steady != null && at != null && _draftKind == VectorKind.stroke) {
      final (x, y) = steady.filter(position.dx, position.dy, at);
      place = Offset(x, y);
      _draftSeen = viewport.point(position.dx, position.dy);
    }
    final string = _string;
    if (string != null && _draftKind == VectorKind.stroke) {
      final (x, y) = string.pull(place.dx, place.dy);
      place = Offset(x, y);
    }
    final raw = viewport.point(place.dx, place.dy);
    _draftRawEnd = raw;
    if (_draftKind == VectorKind.stroke) {
      if (_draft.length >= 100000) return;
      final previous = _draft.last;
      // A move that the eye cannot see is not kept (D-08).
      final dx = (raw.x - previous.x) * viewport.scale;
      final dy = (raw.y - previous.y) * viewport.scale;
      if (dx * dx + dy * dy < unseenMovePixels * unseenMovePixels) return;
      _draft.add(raw);
      _draftStroke!.lineTo(raw);
      final pressures = _drafting.pressures;
      if (pressures != null) pressures.add(pressure ?? pressures.last);
      _markDraft();
      // The tool keeps sounding while it travels on the sheet.
      _gesture.travel(position, at, pressure: pressure);
    } else {
      _draft[1] = _shapeEndFrom(_draft.first, raw, _draftKind);
      _hearPencil(position, at);
    }
    _revision++;
    // Pointer samples repaint the page without rebuilding the toolbars.
    _canvasRepaint.value++;
  }

  // The marks of the trait being drawn, for a tool of 1.1 or a stylus: the
  // core gives those of the new segments only, the first ones never change
  // as the trait grows. A lone dot has marks of its own, made again once
  // the trait leaves it.
  void _markDraft() {
    final drawn = _drafting;
    if (!drawn.tool.paintsMarks && drawn.pressures == null) return;
    final points = drawn.points;
    if (points.isEmpty) return;
    final pressures = drawn.pressures;
    try {
      if (points.length == 1 || drawn.markedSegments == 0) {
        drawn.marks.clear();
      }
      final from = points.length == 1 ? 0 : drawn.markedSegments;
      // The core keeps the trait (Color 1.4): each sample sends its new
      // points alone, and the core reaches the new segments at once.
      var live = drawn.live;
      if (live == null || live.length > points.length) {
        drawn.forgetLive();
        live = drawn.live = RustDocument.liveStroke(
          width: drawn.width,
          rgb: drawn.rgb,
          tool: drawn.tool,
          seed: drawn.seed,
          pressed: pressures != null,
        );
      }
      final marks = live != null && live.addFrom(points, pressures)
          ? live.marks(from)
          : RustDocument.strokeMarks(
              points,
              pressures: pressures == null
                  ? null
                  : Uint8List.fromList(pressures),
              width: drawn.width,
              rgb: drawn.rgb,
              tool: drawn.tool,
              seed: drawn.seed,
              from: from,
            );
      if (marks != null) {
        addLiveMarks(
          drawn.marks,
          marks,
          alongTheTrait: drawn.tool == BrushTool.rainbow,
        );
      }
      drawn.markedSegments = points.length - 1;
    } catch (_) {
      // Without the marks the trait is still drawn when it is finished.
    }
  }

  /// The pencil of a line, a rectangle, an oval or a shape touches the sheet
  /// once the press has become a drag, and is heard while it goes on. A
  /// stamp that is sized by a drag makes no sound before it is posed.
  void _hearPencil(Offset position, Duration? at) {
    if (_draftKind == VectorKind.stamp) return;
    if (_shapeHeard) {
      _gesture.travel(position, at);
      return;
    }
    final pressed = _pressPosition;
    if (pressed == null ||
        at == null ||
        (position - pressed).distance < clickTravel(touch: _pressByTouch)) {
      return;
    }
    _shapeHeard = true;
    _gesture.touch(SoundVoice.pencil, position, at);
  }

  void _pointerMove(PointerEvent event, DocumentViewport viewport) {
    if (_panPointer == event.pointer) {
      final start = _panStart;
      if (start != null) {
        _panTravel = math.max(
          _panTravel,
          (event.localPosition - start).distance,
        );
      }
      _panTo(event.localPosition);
      return;
    }
    if (_pointer == event.pointer && _selectionStart != null) {
      final pressed = _pressPosition;
      if (pressed != null) {
        _pressTravel = math.max(
          _pressTravel,
          (event.localPosition - pressed).distance,
        );
      }
      _dragSelectionTo(event.localPosition, viewport);
      return;
    }
    if (_pointer == event.pointer && _erasing) {
      // The eraser goes in a straight line from one sample to the next: a
      // quick hand jumps over nothing. Beyond the edge of the sheet the
      // core keeps only what can reach it.
      final from = _eraserLast ?? event.localPosition;
      final to = event.localPosition;
      if (from == to) return;
      _eraserLast = to;
      // It is heard while it rubs the sheet, from where it comes onto it,
      // and falls silent beside it.
      if (!viewport.contains(to.dx, to.dy)) {
        _gesture.lift();
      } else if (_gesture.voice == SoundVoice.eraser) {
        _gesture.travel(to, event.timeStamp, pressure: _pressureOf(event));
      } else {
        _gesture.touch(
          SoundVoice.eraser,
          to,
          event.timeStamp,
          pressure: _pressureOf(event),
        );
      }
      _rub([
        viewport.pointBeyond(from.dx, from.dy),
        viewport.pointBeyond(to.dx, to.dy),
      ], viewport.scale);
      return;
    }
    if (_pointer == event.pointer && _potHeld) {
      _potAt = event.localPosition;
      return;
    }
    if (_pointer != event.pointer || _draft.isEmpty) return;
    final pressed = _pressPosition;
    if (pressed != null) {
      _pressTravel = math.max(
        _pressTravel,
        (event.localPosition - pressed).distance,
      );
    }
    _extendDraftTo(
      event.localPosition,
      viewport,
      at: event.timeStamp,
      pressure: _pressureOf(event),
    );
  }

  /// The press that was just released was a click, and the options ask for
  /// gestures without a held button: what the press began goes on with the
  /// pointer until the next click. True when it does. A finger has no
  /// pointer that moves without touching: it keeps its own gestures.
  bool _beginLatch() {
    final pressed = _pressPosition;
    if (!_options.clicksHold ||
        !_pressByMouse ||
        pressed == null ||
        _pressTravel >= clickTravel(touch: false)) {
      return false;
    }
    if (_selectionStart != null) {
      // A click chooses an element; a click on the chosen one takes it.
      if (!_pressOnChosen) {
        // The click that chose it did not mean to move it: the little way
        // a hand trembles while it clicks is not kept.
        _selectionOffset.value = Offset.zero;
        _guardBounce(pressed);
        return false;
      }
      _latch = _Latch.move;
    } else if (_draft.isNotEmpty &&
        _draftKind == VectorKind.stroke &&
        !_erasing &&
        _textAnchor == null) {
      _latch = _Latch.stroke;
    } else {
      return false;
    }
    _guardBounce(pressed);
    _pointer = _latchPointer;
    _pressPosition = null;
    // A trait begun this way was heard when the brush touched the sheet.
    if (_latch != _Latch.stroke) _sound(StudioSound.click);
    setState(() {
      _revision++;
    });
    return true;
  }

  /// The same for the hand that moves the sheet: a click with it takes the
  /// sheet, the next click lets it go.
  bool _beginPanLatch() {
    final pressed = _panStart;
    if (!_options.clicksHold ||
        !_panning ||
        !_panByMouse ||
        pressed == null ||
        _panTravel >= clickTravel(touch: false)) {
      return false;
    }
    _guardBounce(pressed);
    _latch = _Latch.pan;
    _panPointer = _latchPointer;
    _panStart = null;
    _sound(StudioSound.click);
    setState(() {});
    return true;
  }

  /// Ends what a click began and keeps it: the trait is drawn, the element
  /// stays where it is, the sheet where the hand left it. By the next click,
  /// or when the pointer leaves the frame of the sheet.
  void _endLatch() {
    final latch = _latch;
    if (latch == null) return;
    _finishStroke();
    if (latch != _Latch.stroke) _sound(StudioSound.click);
    if (mounted) setState(() {});
  }

  /// A command asked while such a gesture goes on — by a key, a menu, a
  /// button reached without the mouse — first keeps what the gesture has
  /// made, as the next click would. Only Échap gives it up.
  @override
  void _settleLatch() {
    if (_latch != null) _endLatch();
  }

  void _guardBounce(Offset position) {
    _bounceAt = position;
    _bounceTimer?.cancel();
    _bounceTimer = Timer(_bounceTime, () => _bounceAt = null);
  }

  bool _isBounce(PointerDownEvent event) {
    final at = _bounceAt;
    return at != null &&
        _options.clicksHold &&
        event.kind == PointerDeviceKind.mouse &&
        (event.localPosition - at).distance <= _bounceReach;
  }

  /// Ends the gesture in progress, keeping what it has drawn. [released] is
  /// true only when the pointer itself was released: a command that settles
  /// a gesture before it runs (a menu, a key, a dialog) must not open the
  /// text dialog under its own.
  @override
  void _finishStroke({bool released = false}) {
    if (released && _beginLatch()) return;
    // The tool leaves the sheet: what it plays ends by itself.
    _gesture.lift();
    _latch = null;
    _endViewGesture();
    _finishSelectionDrag();
    if (_potHeld) {
      // The finger that held the paint pot is lifted: the paint flows where
      // it was, on the sheet; beside the sheet, and when a command ended
      // the gesture, nothing is poured.
      final at = _potAt;
      final viewport = _keyViewport;
      _potHeld = false;
      _potAt = null;
      _pointer = null;
      _pressPosition = null;
      if (released &&
          at != null &&
          viewport != null &&
          viewport.contains(at.dx, at.dy)) {
        _fillWithSplash(
          viewport.point(at.dx, at.dy),
          viewport.scale,
          _liftedAt,
        );
      }
      return;
    }
    if (_erasing) {
      _endRub();
      _pointer = null;
      return;
    }
    final textAnchor = _textAnchor;
    if (textAnchor != null) {
      _textAnchor = null;
      _pointer = null;
      if (released) unawaited(_createText(textAnchor));
      return;
    }
    if (_draft.isEmpty) return;
    final points = _draft;
    final fromAnchor = _draftFromAnchor;
    final rawEnd = _draftRawEnd;
    final seen = _draftSeen;
    _steady = null;
    _string = null;
    _draftSeen = null;
    // A press that stayed where it began is a click, told on the screen.
    final clicked =
        released && _pressTravel < clickTravel(touch: _pressByTouch);
    _draft = [];
    _draftStroke = null;
    _draftRawEnd = null;
    _pointer = null;
    _draftFromAnchor = false;
    _pressPosition = null;
    try {
      // One FFI call for the completed gesture.
      if (_draftKind == VectorKind.stroke) {
        // The brush was heard while it travelled: nothing when it lifts.
        // A smoothed trait ends where the pointer is, not where its filter
        // was; then only the points that the eye can see are kept.
        final pressures = _drafting.pressures;
        if (seen != null &&
            (seen.x != points.last.x || seen.y != points.last.y)) {
          points.add(seen);
          pressures?.add(pressures.last);
        }
        _addTrait(points, pressures);
      } else if (_draftKind == VectorKind.stamp) {
        final box = _stampBox(points.first, points.last);
        final look = _drafting.stampLook;
        if (look.isPlain) {
          _document!.addStamp(
            box.first,
            box.second,
            stamp: _draftStamp,
            rgb: _draftColor,
          );
        } else {
          // Turned or mirrored before it is posed (Color 1.1).
          _document!.addObject(
            VectorKind.stamp,
            [box.first, box.second],
            rgb: _draftColor,
            width: 1,
            param: _draftStamp,
            look: look,
          );
        }
        _sound(StudioSound.stamp);
      } else {
        var makes = isUsableShape(_draftKind, points.first, points.last);
        if (fromAnchor) {
          // The second click of a shape made of two. Where it lands is told
          // on the screen, as the hand sees it, whatever the zoom.
          final end = rawEnd ?? points.last;
          final away =
              math.sqrt(
                math.pow(end.x - points.first.x, 2) +
                    math.pow(end.y - points.first.y, 2),
              ) *
              (_view?.scale ?? 1);
          if (away <= shapeMarkReach(touch: _pressByTouch)) {
            // On the little circle itself: the circle goes, nothing is
            // drawn. A double click leaves no speck on the sheet.
            _shapeAnchor = null;
            makes = false;
          } else if (makes) {
            _shapeAnchor = null;
          }
          // Elsewhere, where no shape can hold — level with the first click
          // for a rectangle or an oval — the circle keeps waiting.
        } else if (clicked && madeOfTwoClicks(_draftKind)) {
          // A click that did not move poses where the shape starts, and
          // draws nothing: a speck left by a trembling hand is not a shape.
          _shapeAnchor = ShapeAnchor(points.first, _draftKind);
          makes = false;
          _sound(StudioSound.click);
        }
        if (!makes) {
          if (mounted) {
            setState(() {
              _revision++;
            });
          }
          return;
        }
        if (_draftKind == VectorKind.contour) {
          // A shape of 1.1: its outline in the box of the two corners.
          _document!.addObject(
            VectorKind.contour,
            RustDocument.shapeOutline(
              _drafting.shape ?? _newShape,
              points.first,
              points.last,
            ),
            rgb: _draftColor,
            width: _draftWidth,
            fillRgb: _draftFillRgb,
          );
        } else {
          _document!.addShape(
            _draftKind,
            points.first,
            points.last,
            rgb: _draftColor,
            width: _draftWidth,
            fillRgb: _draftFillRgb,
          );
        }
        // A shape drawn by a drag was heard while it was drawn; one made of
        // two clicks is heard as it appears.
        if (!_shapeHeard) _sound(StudioSound.shape);
      }
      _refreshAfterMutation();
    } catch (error) {
      _error(error);
    }
    if (mounted) {
      setState(() {
        _revision++;
      });
    }
  }

  // A finished trait becomes what its tool makes of it: a trait painted as
  // a line, its marks (a tool of 1.1, a stylus), the same wherever a magic
  // repeats it, or, with the magnet, the shape it draws.
  void _addTrait(List<DocumentPoint> points, List<int>? pressures) {
    final document = _document!;
    final drawn = _drafting;
    if (_tool == StudioTool.magnet) {
      final shape = document.recogniseShape(points);
      if (shape != null) {
        _addMagnetShape(shape);
        return;
      }
    }
    final look = ObjectLook(tool: drawn.tool, seed: drawn.seed);
    // A trait painted as a line keeps the points the eye can see; marks
    // keep every point, so that the sheet shows what was drawn.
    final marked = drawn.tool.paintsMarks || pressures != null;
    final kept = marked ? points : _simplified(points);
    final pressed = pressures == null ? null : Uint8List.fromList(pressures);
    if (drawn.copies.isEmpty && look.isPlain && pressed == null) {
      document.addStroke(kept, rgb: _draftColor, width: _draftWidth);
      return;
    }
    document.addObjects([
      NewObject(
        VectorKind.stroke,
        kept,
        rgb: _draftColor,
        width: _draftWidth,
        look: look,
        pressures: pressed,
      ),
      for (final copy in drawn.copies)
        NewObject(
          VectorKind.stroke,
          [
            for (final p in kept)
              DocumentPoint(copy.x(p.x, p.y), copy.y(p.x, p.y)),
          ],
          rgb: _draftColor,
          width: _draftWidth,
          look: look,
          pressures: pressed,
        ),
    ]);
  }

  // The shape the magnet found, as the shape tools make it: filled when
  // they would be.
  void _addMagnetShape(RecognisedShape shape) {
    final document = _document!;
    final fill = _filled ? _fillColor : null;
    final points = shape.points;
    switch (shape.kind) {
      case VectorKind.line:
        document.addShape(
          VectorKind.line,
          points.first,
          points.last,
          rgb: _draftColor,
          width: _draftWidth,
        );
      case VectorKind.rectangle || VectorKind.ellipse:
        document.addObject(
          shape.kind,
          points,
          rgb: _draftColor,
          width: _draftWidth,
          fillRgb: fill,
          look: ObjectLook(rotation: normalAngle(shape.rotation)),
        );
      case VectorKind.contour:
        document.addObject(
          VectorKind.contour,
          points,
          rgb: _draftColor,
          width: _draftWidth,
          fillRgb: fill,
        );
      default:
        // A broken line: a trait of straight pieces.
        document.addStroke(points, rgb: _draftColor, width: _draftWidth);
    }
    _sound(StudioSound.shape);
  }

  /// The points of a trait without those that lie within a quarter of a
  /// pixel of the line through the others, on the screen as it is: fewer
  /// points to paint, to touch, to save and to replay, and the same trait.
  List<DocumentPoint> _simplified(List<DocumentPoint> points) {
    if (points.length <= 2) return points;
    final scale = _view?.scale ?? 1;
    final kept = simplifiedIndices(
      [for (final point in points) point.x],
      [for (final point in points) point.y],
      simplifyPixels / scale,
    );
    return kept.length == points.length
        ? points
        : [for (final index in kept) points[index]];
  }

  static const _stampDragPixels = 18.0;

  /// A real drag sizes the stamp; a click places it at the chosen size,
  /// centred on the pointer and moved just enough to stay on the sheet.
  ({DocumentPoint first, DocumentPoint second}) _stampBox(
    DocumentPoint start,
    DocumentPoint end,
  ) {
    final document = _document!;
    final smallest = stampSizeFor(
      ObjectSize.small,
      width: document.width,
      height: document.height,
    );
    final dragged = math.max((end.x - start.x).abs(), (end.y - start.y).abs());
    // A drag is told from a click on the screen, where the hand moves: a
    // click that trembles by a few pixels poses the chosen size, not a speck.
    // In the units of the sheet the same tremble can be a large distance.
    final draggedPixels = dragged * (_view?.scale ?? 1);
    if (draggedPixels >= _stampDragPixels &&
        dragged >= smallest / 4 &&
        isUsableShape(_draftKind, start, end)) {
      return (first: start, second: end);
    }
    final side = stampSizeFor(
      _stampSize,
      width: document.width,
      height: document.height,
    );
    final left = (start.x - side / 2).clamp(0.0, document.width - side);
    final top = (start.y - side / 2).clamp(0.0, document.height - side);
    return (
      first: DocumentPoint(left.toDouble(), top.toDouble()),
      second: DocumentPoint(left + side, top + side),
    );
  }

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

  static String get _textTooLarge => tr(
    'Ce texte est trop grand pour la feuille. Choisis une taille plus petite ou un texte plus court.',
  );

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

  static String get _allLayersHidden =>
      tr('Tous les calques sont cachés. Ouvre les calques pour en montrer un.');
  // The same in an interface that does not show the layers.
  static String get _allLayersHiddenElsewhere => tr(
    'Tous les calques de ce dessin sont cachés. Un adulte peut en montrer un dans l’interface complète (Options).',
  );

  /// Reports every native command made since [before] undo steps, one by one:
  /// the save state follows the history a single step at a time.
  void _refreshAfterEdits(int before) {
    final document = _document!;
    for (var step = before + 1; step < document.undoCount; step++) {
      _saveState!.editSucceeded(undoCount: step, redoCount: 0);
    }
    if (document.undoCount > before) _refreshAfterMutation();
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

  void _cancelDraft() {
    _gesture.lift();
    _latch = null;
    _endViewGesture();
    _draft = [];
    _draftStroke = null;
    _draftRawEnd = null;
    _steady = null;
    _string = null;
    _draftSeen = null;
    _pointer = null;
    _shapeAnchor = null;
    _draftFromAnchor = false;
    _pressPosition = null;
    if (_erasing) _endRub();
    _textAnchor = null;
    _potHeld = false;
    _potAt = null;
    _selectionStart = null;
    _selectionDragBounds = null;
    _selectionOffset.value = Offset.zero;
    if (mounted) {
      setState(() {
        _revision++;
      });
    }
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
  final _keyClock = Stopwatch()..start();

  /// The part of the studio that hears the pointer for the sheet, for the
  /// switches and a pointer at rest (studio_hands.dart).
  final _surfaceKey = GlobalKey();
  late final _pilot = _StudioPilot(this);
  static const _keyPointerId = 0x4b4559;

  void _pointerUp(PointerUpEvent event, DocumentViewport viewport) {
    if (_fingerUp(event)) return;
    if (_panPointer == event.pointer) {
      _pointerMove(event, viewport);
      if (!_beginPanLatch()) _endViewGesture();
    }
    if (_pointer == event.pointer) {
      _pointerMove(event, viewport);
      _finishStroke(released: true);
    }
  }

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

  void _toggleBigSheet() {
    if (_busy || _confirmationOpen || !_options.viewControls) return;
    _finishStroke();
    setState(() => _bigSheet = !_bigSheet);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // The « retour » of Android does not close the studio: what a child
    // presses by chance there must not end the drawing.
    canPop: !touchFirst,
    child: _studio(context),
  );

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

  void _closeGaletPanel() {
    if (_galetPanel == null || !mounted) return;
    setState(() => _galetPanel = null);
    _focus.requestFocus();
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
    // The pot put down keeps no image of the drawing.
    _pourHintQuiet = null;
    if (tool != StudioTool.fill) _forgetInk();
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

  // The simplest interface leaves the view alone: the sheet stays whole,
  // whatever the wheel, the trackpad or the keyboard ask.
  bool get _viewEnabled =>
      !_busy &&
      !_confirmationOpen &&
      _document != null &&
      _options.viewControls;

  void _changeView(ViewTransform view) {
    _view = view;
    // The shape that follows the pointer between two clicks was drawn for
    // the view of before: it comes back at the next move of the pointer.
    _forgetAnchorEnd();
    _viewRebuild.value++;
  }

  /// A gesture goes on on the sheet — a trait, an element or the view
  /// taken, by a pointer, fingers or a trackpad, with or without a held
  /// button. The decor of a universe then stops where it is, until the
  /// gesture ends: nothing must slow a trait down (Color 1.2).
  bool get _gestureOnSheet =>
      _pointer != null ||
      _panPointer != null ||
      _trackpadPointer != null ||
      _latch != null ||
      _pinching ||
      _fingers.isNotEmpty;

  /// The hand, two fingers or a trackpad are moving the view.
  bool get _viewMoving =>
      _pinching || _panPointer != null || _trackpadPointer != null;

  void _endViewGesture() {
    if (_latch == _Latch.pan) _latch = null;
    _panPointer = null;
    _panLast = null;
    _panStart = null;
    _trackpadPointer = null;
    _trackpadScale = 1;
    // The images followed the view: they are made again where it stopped.
    if (_paintedMoving) _viewRebuild.value++;
    // The room of the sheet changed while a pointer held the view: every
    // end of a gesture comes through here, and the next build fits it.
    if (_viewWaits && mounted) setState(() {});
  }

  void _zoom(double factor) {
    if (!_viewEnabled || _view == null) return;
    _finishStroke();
    _changeView(
      _view!.zoomAt(
        factor,
        anchorX: _view!.viewWidth / 2,
        anchorY: _view!.viewHeight / 2,
      ),
    );
  }

  void _fitView() {
    if (!_viewEnabled || _view == null) return;
    _finishStroke();
    _changeView(_view!.resetToFit());
  }

  void _pointerSignal(PointerSignalEvent event) {
    if (!_viewEnabled ||
        _view == null ||
        _pointer != null ||
        _panPointer != null ||
        _trackpadPointer != null ||
        event is! PointerScrollEvent) {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(event, (signal) {
      final scroll = signal as PointerScrollEvent;
      if (HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isMetaPressed) {
        _changeView(
          _view!.zoomAt(
            math.exp((-scroll.scrollDelta.dy * .002).clamp(-4, 4)),
            anchorX: scroll.localPosition.dx,
            anchorY: scroll.localPosition.dy,
          ),
        );
      } else {
        _changeView(
          _view!.panBy(-scroll.scrollDelta.dx, -scroll.scrollDelta.dy),
        );
      }
    });
  }

  // The fingers on the sheet. Two of them zoom and move the view, as on
  // any tablet: the trait the first one had begun is let go, and no finger
  // draws again before all of them have left the screen.
  final _fingers = <int, Offset>{};
  bool _pinching = false;
  double _pinchDistance = 0;
  Offset _pinchFocus = Offset.zero;

  bool _drawsOrHolds(int pointer) =>
      pointer == _pointer || pointer == _panPointer;

  void _startPinch() {
    final points = _fingers.values.take(2).toList();
    _pinchDistance = (points[0] - points[1]).distance;
    _pinchFocus = (points[0] + points[1]) / 2;
  }

  /// A finger that comes down. True when it is no business of the tools:
  /// a second finger, which zooms and moves the view with the first.
  bool _fingerDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch) return false;
    // A hand that rests while a pen draws: none of its fingers is heard,
    // and they make no gesture of two fingers (D-08).
    if (_pointer != null && _isPen(_drawingKind)) return true;
    _fingers[event.pointer] = event.localPosition;
    if (_fingers.length < 2 && !_pinching) return false;
    if (!_pinching && _viewEnabled && _view != null) {
      // What the first finger began is not kept: it was the start of a
      // gesture of two fingers.
      if (_pointer != null) _cancelDraft();
      _pinching = true;
    }
    if (_pinching && _fingers.length >= 2) _startPinch();
    return true;
  }

  bool _fingerMove(PointerMoveEvent event) {
    if (event.kind != PointerDeviceKind.touch ||
        !_fingers.containsKey(event.pointer)) {
      return false;
    }
    _fingers[event.pointer] = event.localPosition;
    // While a pen draws, the hand that rests is not heard (D-08).
    if (_pointer != null && _isPen(_drawingKind)) return true;
    // Without the view to move, the finger that draws goes on drawing and
    // the others are not heard.
    if (!_pinching) {
      return _fingers.length >= 2 && !_drawsOrHolds(event.pointer);
    }
    if (_fingers.length < 2 || _view == null || !_viewEnabled) return true;
    final points = _fingers.values.take(2).toList();
    final distance = (points[0] - points[1]).distance;
    final focus = (points[0] + points[1]) / 2;
    var view = _view!;
    if (_pinchDistance > 0 && distance > 0) {
      view = view.zoomAt(
        distance / _pinchDistance,
        anchorX: focus.dx,
        anchorY: focus.dy,
      );
    }
    final moved = focus - _pinchFocus;
    _changeView(view.panBy(moved.dx, moved.dy));
    _pinchDistance = distance;
    _pinchFocus = focus;
    return true;
  }

  /// A finger that leaves. True when it was one of a gesture of several.
  bool _fingerUp(PointerEvent event) {
    if (event.kind != PointerDeviceKind.touch ||
        !_fingers.containsKey(event.pointer)) {
      return false;
    }
    final several =
        _pinching || (_fingers.length >= 2 && !_drawsOrHolds(event.pointer));
    _fingers.remove(event.pointer);
    if (_fingers.isEmpty && _pinching) {
      _pinching = false;
      _endViewGesture();
    } else if (_pinching && _fingers.length >= 2) {
      _startPinch();
    }
    return several;
  }

  void _trackpadStart(PointerPanZoomStartEvent event) {
    if (!_viewEnabled ||
        _view == null ||
        _pointer != null ||
        _panPointer != null ||
        _trackpadPointer != null) {
      return;
    }
    _trackpadPointer = event.pointer;
    _trackpadScale = 1;
  }

  void _trackpadUpdate(PointerPanZoomUpdateEvent event) {
    if (_trackpadPointer != event.pointer || !_viewEnabled) return;
    var view = _view!;
    if (event.scale.isFinite && event.scale > 0) {
      final anchor = event.localPosition + event.pan - event.panDelta;
      view = view.zoomAt(
        event.scale / _trackpadScale,
        anchorX: anchor.dx,
        anchorY: anchor.dy,
      );
      _trackpadScale = event.scale;
    }
    _changeView(view.panBy(event.panDelta.dx, event.panDelta.dy));
  }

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

  /// The stage of the sheet: where it is drawn and touched, in the studio
  /// of the pebbles [galets]. The decor and its names are laid behind and
  /// over it by the studio, on the whole window, and nothing is written
  /// around the sheet.
  Widget _canvas(GaletsLayout galets) => LayoutBuilder(
    builder: (context, constraints) {
      // The room that the pebbles keep around the sheet.
      final sheetPadding = galets.padding;
      // While a pointer is down the view keeps the size it had at the press.
      // A control that appears under the sheet, a sentence that wraps or a
      // window that is resized would otherwise slide the sheet under the
      // pointer, and the element or the trait with it. The view catches up
      // at the first build after the gesture.
      // The same between the two clicks of a shape: the little circle must
      // stay where the first click was, though the sentence of help changes.
      final held =
          _pointer != null ||
          _panPointer != null ||
          _trackpadPointer != null ||
          _shapeAnchor != null;
      if (_view == null) {
        _view = ViewTransform.fit(
          viewWidth: constraints.maxWidth,
          viewHeight: constraints.maxHeight,
          padding: sheetPadding,
          documentWidth: _document!.width.toDouble(),
          documentHeight: _document!.height.toDouble(),
        );
      } else if (!held) {
        _view = _view!.resize(
          viewWidth: constraints.maxWidth,
          viewHeight: constraints.maxHeight,
          padding: sheetPadding,
        );
        _viewWaits = false;
      } else if (_view!.viewWidth != constraints.maxWidth ||
          _view!.viewHeight != constraints.maxHeight) {
        // The end of the gesture asks for the build that catches up.
        _viewWaits = true;
      }
      return ValueListenableBuilder<int>(
        valueListenable: _viewRebuild,
        builder: (context, _, child) {
          final viewport = DocumentViewport.fromTransform(_view!);
          // What the pointer of the keyboard moves on (Color 1.1).
          _keyViewport = viewport;
          _keySheetSize = constraints.biggest;
          // The tool, the colour, a size or the view may have changed: the
          // pointer and the preview over the sheet follow (Color 1.2).
          _refreshHint();
          // The pebbles have the whole window behind the stage, and the
          // studio lays the decor there itself: nothing is painted under
          // the sheet here but its shadow.
          return Stack(
            children: [
              // Among the pebbles the sheet floats: its shadow, wherever
              // the view shows it.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: GaletSheetShadow(
                      Rect.fromLTWH(
                        viewport.left,
                        viewport.top,
                        viewport.width,
                        viewport.height,
                      ),
                      look: studioLook.value,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Semantics(
                  key: _surfaceKey,
                  label: forTouch(
                    trf(
                      'Feuille de dessin {0} par {1} unités. Souris ou stylet.',
                      [_document!.width, _document!.height],
                    ),
                  ),
                  child: _StageMouseRegion(
                    // The interface draws the pointer of the tool itself,
                    // « la pointe » (Color 1.2): the pointer of the
                    // system shows only where it says more — the hand
                    // that moves the sheet, the pipette, and beside the
                    // sheet over a decor.
                    held: _panning || _spaceHeld
                        ? SystemMouseCursors.grab
                        : _picking
                        ? SystemMouseCursors.precise
                        : null,
                    beside: _stageCursor,
                    onEnter: (event) {
                      _hintFollows(event);
                      _refreshHint();
                    },
                    onExit: (_) {
                      _forgetAnchorEnd();
                      // A gesture without a held button ends where the
                      // pointer leaves the frame of the sheet.
                      _endLatch();
                      _hintLeft();
                      _asking.lift();
                    },
                    child: Listener(
                      key: const Key('drawingSurface'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (raw) {
                        final event = _touchShifted(raw);
                        _decorDown(event);
                        if (!_fingerDown(event)) {
                          _hintFollows(event);
                          _pointerDown(event, viewport);
                        }
                        _refreshHint();
                      },
                      onPointerMove: (raw) {
                        final event = _touchShifted(raw);
                        _asking.move(event.localPosition + _stageOrigin);
                        if (!_fingerMove(event)) {
                          _hintFollows(event);
                          _pointerMove(event, viewport);
                        }
                        _refreshHint();
                      },
                      onPointerHover: (event) {
                        _hintFollows(event);
                        _pointerHover(event, viewport);
                        _refreshHint();
                      },
                      onPointerSignal: _pointerSignal,
                      onPointerPanZoomStart: _trackpadStart,
                      onPointerPanZoomUpdate: _trackpadUpdate,
                      onPointerPanZoomEnd: (event) {
                        if (_trackpadPointer == event.pointer) {
                          _endViewGesture();
                        }
                      },
                      onPointerUp: (raw) {
                        final event = _touchShifted(raw);
                        _asking.lift();
                        _liftedAt = raw.position;
                        final magicBefore = _tool == StudioTool.magic
                            ? _document?.undoCount
                            : null;
                        _pointerUp(event, viewport);
                        if (magicBefore != null &&
                            _document?.undoCount != magicBefore &&
                            softEffectsHere(context)) {
                          showSparkles(context, raw.position);
                        }
                        _hintLifted(event);
                        _refreshHint();
                      },
                      onPointerCancel: (event) {
                        _asking.lift();
                        _hintLifted(event);
                        if (!_fingerUp(event)) {
                          if (_panPointer == event.pointer) {
                            _endViewGesture();
                          }
                          if (_pointer == event.pointer) _cancelDraft();
                        }
                        _refreshHint();
                      },
                      // The picture of the sheet, as the reference
                      // images of test/reference_images_test.dart take it.
                      child: RepaintBoundary(
                        key: const Key('sheetPicture'),
                        child: CustomPaint(
                          painter: DocumentPainter(
                            viewport: viewport,
                            paperRgb: _document!.paperRgb,
                            background: _backgroundImage,
                            strokes: _strokes,
                            paintOrder: _document!.paintOrder,
                            draft: _drafting,
                            repaint: _canvasRepaint,
                            revision: _revision,
                            selectedIndex: _selectedIndex,
                            selectionBounds: _selectedPaintBounds,
                            selectionOffset: _selectionOffset,
                            // What is being drawn lies on the active layer,
                            // under the layers above it: on a colouring
                            // page, under the lines of the page, as it will
                            // once the pointer is released.
                            draftDepth: draftDepthOf(
                              strokes: _strokes,
                              paintOrder: _document!.paintOrder,
                              layers: _document!.layers,
                              activeLayer: _document!.activeLayer,
                            ),
                            anchor: _shapeAnchor,
                            anchorDrawn: _draftFromAnchor,
                            anchorRgb: _color,
                            anchorWidth: _width,
                            anchorFillRgb: _filled && _tool.drawsFillableShape
                                ? _fillColor
                                : null,
                            anchorShape: _newShape,
                            images: _sheetImages,
                            pixelRatio: MediaQuery.devicePixelRatioOf(context),
                            viewMoving: _paintedMoving = _viewMoving,
                            currentStrokes: () => _strokes,
                          ),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // « La pointe » of the tool, and what a press would do
              // where it is (Color 1.2): painted apart from the sheet,
              // which a pointer that moves never paints again.
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      key: const Key('sheetHint'),
                      painter: SheetHintPainter(
                        viewport: viewport,
                        hint: _hint,
                      ),
                    ),
                  ),
                ),
              ),
              // The pointer of the keyboard or the gamepad (Color 1.1).
              if (_keyPointerAt != null &&
                  (_options.keyboardPointer ||
                      _options.switches != SwitchMode.off))
                Positioned(
                  left: _keyPointerAt!.dx - 14,
                  top: _keyPointerAt!.dy - 14,
                  child: IgnorePointer(
                    child: CustomPaint(
                      key: const Key('keyPointer'),
                      size: const Size.square(28),
                      painter: KeyPointerPainter(pressed: _keyDown),
                    ),
                  ),
                ),
              // While the pot reads the drawing: nothing to see, it is quick;
              // the tests wait for it to go.
              if (_pouring)
                const Positioned(
                  left: 0,
                  top: 0,
                  child: SizedBox.shrink(key: Key('pouring')),
                ),
              if (_busyLabel != null)
                Positioned.fill(
                  child: Semantics(
                    liveRegion: true,
                    child: ColoredBox(
                      color: const Color(0xeafffefa),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(child: Text(_busyLabel!)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    },
  );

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
}

/// What the album needs to draw the card of a save, captured with its bytes.
class _GalleryCard {
  _GalleryCard(
    this.elements, {
    required this.width,
    required this.height,
    required this.count,
    required this.paperRgb,
    required this.background,
  });
  final List<RenderedElement> elements;
  final int width;
  final int height;
  final int count;
  final int paperRgb;

  /// An owned handle of the image background, released by [dispose].
  ui.Image? background;

  void dispose() {
    background?.dispose();
    background = null;
  }
}

/// The frame of the sheet for a mouse: its pointer is [held] while the
/// studio holds one — the hand, the pipette — and otherwise the one of
/// [beside], which changes when the pointer goes from the sheet to the
/// decor beside it. Only this region is built again then, not what it
/// holds.
class _StageMouseRegion extends StatelessWidget {
  const _StageMouseRegion({
    required this.held,
    required this.beside,
    required this.onEnter,
    required this.onExit,
    required this.child,
  });
  final MouseCursor? held;
  final ValueListenable<MouseCursor> beside;
  final PointerEnterEventListener onEnter;
  final PointerExitEventListener onExit;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<MouseCursor>(
    valueListenable: beside,
    child: child,
    builder: (context, cursor, child) => MouseRegion(
      cursor: held ?? cursor,
      onEnter: onEnter,
      onExit: onExit,
      child: child,
    ),
  );
}

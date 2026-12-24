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
import 'error_watch.dart';
import 'help_dialog.dart';
import 'french.dart';
import 'gallery_dialog.dart';
import 'baked_pictures.dart';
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
import 'studio_start.dart';
import 'studio_theme.dart';
import 'symmetry.dart';

part 'studio_core.dart';
part 'studio_decor.dart';
part 'studio_documents.dart';
part 'studio_galets.dart';
part 'studio_gestures.dart';
part 'studio_hands.dart';
part 'studio_hint.dart';
part 'studio_keyboard.dart';
part 'studio_panels.dart';
part 'studio_pot.dart';
part 'studio_selection.dart';
part 'studio_sheet.dart';
part 'studio_tools.dart';
part 'studio_view.dart';
part 'studio_windows.dart';

/// [arguments]: on Windows and Linux, the drawing whose file was opened by a
/// double-click (Color 1.5).
Future<void> main([List<String> arguments = const []]) async {
  WidgetsFlutterBinding.ensureInitialized();
  watchForErrors();
  if (Platform.isMacOS) {
    WidgetsBinding.instance.platformMenuDelegate = PatientMenuDelegate();
  }
  // What Color needs before its first image is asked for all at once: the
  // files of its folder are read together, not one after the other, while
  // the core is opened (Color 1.5).
  //
  // A telephone is turned on its side, and the bars of the system give the
  // studio their room.
  final turned = prepareTouchScreen();
  // The builds of trial of the launchers check the device first; a build
  // for the stores has nothing of it.
  if (deviceSelfTest) await runDeviceSelfTest();
  final (opening, colours, childStamps, starting) = (
    StudioOptionsStore.open(),
    KeptColours.open(),
    OwnStamps.open(),
    StudioStart.open(const StudioFiles()),
  );
  final universes = UniverseCatalog.instance;
  // The options are read before the first frame: a studio set for a small
  // child never shows the whole interface first.
  final options = await opening;
  // And in the language they ask for, from the first frame.
  appLanguage.value = languageOf(options.value.language);
  // And in the universe they name: the first frame wears its colours.
  final universe = universes.named(options.value.universe);
  studioLook.value = universe.look;
  wornUniverse = universe;
  final kept = await colours;
  final stamps = await childStamps;
  final start = await starting;
  await turned;
  BakedPictures.letStudioComeFirst();
  runApp(
    EduPaintApp(
      options: options,
      sounds: SystemSounds(),
      voice: SystemVoice(),
      keptColours: kept,
      ownStamps: stamps,
      start: start,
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
    this.start,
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

  /// Where the studio keeps its drawings, when main() found it before the
  /// first image and no drawing waits there to be taken up again; else the
  /// studio looks for itself, once it is shown.
  final StudioStart? start;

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
      start: start,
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
    this.start,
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
  final StudioStart? start;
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

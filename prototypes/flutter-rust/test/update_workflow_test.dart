// SPDX-License-Identifier: MIT
// A tablet through the updates of Color (1.4.1), in the studio itself: real
// folders, real files, real drawings; only the recovery copy is in memory.
// The system gives the application a new folder at each update, as the
// iPhone and the iPad do.
import 'dart:async';
import 'dart:io';

import 'package:edupaint_flutter_study/gallery_storage.dart';
import 'package:edupaint_flutter_study/platform_words.dart';
import 'package:edupaint_flutter_study/project_storage.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/studio_files.dart';
import 'package:edupaint_flutter_study/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_files.dart';
import 'support/studio_driver.dart';

final _s = Platform.pathSeparator;

/// The real album, its work on the real clock: the studio only waits for
/// the answers.
class _Album extends GalleryStorage {
  _Album({required super.directory, required super.ownDrawings});

  // An error does not cross from one zone to another by itself.
  static Future<T> _real<T>(Future<T> Function() work) {
    final answer = Completer<T>();
    Zone.root.run(
      () => work().then(answer.complete, onError: answer.completeError),
    );
    return answer.future;
  }

  @override
  Future<List<GalleryEntry>> list() => _real(super.list);
  @override
  Future<List<GalleryEntry>> listRemoved() => _real(super.listRemoved);
  @override
  Future<List<UncardedDrawing>> uncarded() => _real(super.uncarded);
  @override
  Future<Uint8List> readThumbnail(GalleryEntry entry) =>
      _real(() => super.readThumbnail(entry));
  @override
  Future<Uint8List?> readCopy(GalleryEntry entry) =>
      _real(() => super.readCopy(entry));
  @override
  Future<void> forget(GalleryEntry entry) => _real(() => super.forget(entry));
  @override
  Future<void> restore(GalleryEntry entry) => _real(() => super.restore(entry));
  @override
  Future<void> remember({
    required String sourcePath,
    required String name,
    required Uint8List project,
    required Uint8List thumbnailPng,
    required int width,
    required int height,
    required int elementCount,
    DateTime? savedAt,
    bool ifAbsent = false,
    Uint8List? access,
  }) => _real(
    () => super.remember(
      sourcePath: sourcePath,
      name: name,
      project: project,
      thumbnailPng: thumbnailPng,
      width: width,
      height: height,
      elementCount: elementCount,
      savedAt: savedAt,
      ifAbsent: ifAbsent,
      access: access,
    ),
  );
}

/// The same for the files.
class _Files extends StudioFiles {
  _Files(String documents)
    : super(mobile: true, documentsDirectory: () async => documents);
  @override
  Future<String?> chooseSave({String? currentPath}) =>
      _Album._real(() async => super.chooseSave(currentPath: currentPath));

  // As on a tablet, whatever the computer of the test: on a Mac the studio
  // hands the file to the system.
  @override
  Future<void> write(String path, Uint8List bytes) =>
      _Album._real(() => ProjectStorage.writeAtomicBytes(path, bytes));
  @override
  Future<Uint8List> read(String path) => _Album._real(() => super.read(path));
  @override
  Future<PreparedProject> readPrepared(String path) =>
      _Album._real(() => super.readPrepared(path));
}

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  late Directory root;
  late Directory container;

  setUp(() {
    debugTouchFirstOverride = true;
    root = Directory.systemTemp.createTempSync('color-updates-');
    container = Directory('${root.path}${_s}AAAA')..createSync();
  });
  tearDown(() {
    debugTouchFirstOverride = null;
    root.deleteSync(recursive: true);
  });

  void update(String name) =>
      container = container.renameSync('${root.path}$_s$name');

  String dessins() => '${container.path}${_s}Documents${_s}Dessins';
  List<String> drawings() => [
    for (final item in Directory(dessins()).listSync().whereType<File>())
      item.uri.pathSegments.last,
  ]..sort();
  Directory album() => Directory('${container.path}${_s}gallery');
  int cards() => album().existsSync()
      ? album().listSync().where((f) => f.path.endsWith('.card')).length
      : 0;

  int countIn(String name) {
    final document = RustDocument.fromProject(
      File('${dessins()}$_s$name').readAsBytesSync(),
    );
    try {
      return document.count;
    } finally {
      document.dispose();
    }
  }

  /// The disk and the engine run on the real clock, the studio on its own:
  /// both turn until [done].
  Future<void> until(
    WidgetTester tester,
    bool Function() done, {
    String? what,
  }) async {
    // A Mac makes sure of each file on its disk, which takes its time.
    final patience = Stopwatch()..start();
    while (patience.elapsed < const Duration(seconds: 90)) {
      if (done()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    fail('Never happened: ${what ?? 'what the test waits for'}');
  }

  Future<void> rest(WidgetTester tester, [int turns = 30]) async {
    for (var turn = 0; turn < turns; turn++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  /// A start of Color, on the folders of the moment.
  Future<StudioDriver> start(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 820);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final files = _Files('${container.path}${_s}Documents');
    final own = await tester.runAsync(files.ownDrawingsHere);
    await tester.pumpWidget(
      EduPaintApp(
        key: UniqueKey(),
        files: files,
        recoveryStorage: MemoryRecovery(),
        gallery: _Album(directory: album(), ownDrawings: own),
      ),
    );
    await tester.pumpAndSettle();
    return StudioDriver(tester);
  }

  Future<void> trait(StudioDriver studio, double y) async {
    await studio.tap('tool-stroke');
    await studio.drag(studio.at(200, y), studio.at(700, y + 40));
  }

  bool idle(WidgetTester tester) => StudioDriver(tester).menu.onSave != null;

  Future<void> save(StudioDriver studio) async {
    final tester = studio.tester;
    studio.menu.onSave!();
    await until(tester, () => !studio.isDirty && idle(tester), what: 'saved');
    await rest(tester);
  }

  Finder cardsShown() => find.byWidgetPredicate(
    (widget) =>
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith('gallery-open-'),
  );

  Future<void> openAlbum(StudioDriver studio) async {
    studio.menu.onGallery!();
    // While the album is read a wheel turns: nothing settles before.
    await until(
      studio.tester,
      () =>
          find.byKey(const Key('closeGallery')).evaluate().isNotEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty,
      what: 'the album read',
    );
    await rest(studio.tester);
  }

  testWidgets(
    'a drawing saved, updated, reopened and saved again stays one drawing',
    (tester) async {
      var studio = await start(tester);
      await trait(studio, 200);
      await save(studio);
      expect(drawings(), ['Mon dessin.edupaint']);
      await until(tester, () => cards() == 1, what: 'its card');
      await studio.finish();

      for (final (round, name) in ['BBBB', 'CCCC'].indexed) {
        update(name);
        studio = await start(tester);
        await openAlbum(studio);
        expect(cardsShown(), findsOneWidget);
        await tester.tap(cardsShown());
        await until(
          tester,
          () =>
              idle(tester) &&
              drawingCaption(tester).contains('projet enregistré'),
          what: 'reopened',
        );
        await tester.pumpAndSettle();
        studio.expectCount(round + 1);
        expect(studio.isDirty, isFalse);
        // It is the file itself, not a copy from the album.
        expect(await studio.status(), isNot(contains('repris de la galerie')));
        await studio.closePanel();
        await trait(studio, 300 + 100.0 * round);
        await save(studio);
        expect(drawings(), ['Mon dessin.edupaint'], reason: 'the same file');
        expect(countIn('Mon dessin.edupaint'), round + 2);
        expect(cards(), 1);
        await studio.finish();
      }
      expect(tester.takeException(), isNull);
    },
    skip: !available,
  );

  testWidgets('drawings that lost their cards get them again, by themselves', (
    tester,
  ) async {
    Directory(dessins()).createSync(recursive: true);
    for (var i = 1; i <= 30; i++) {
      final drawing = RustDocument();
      for (var k = 0; k <= i % 3; k++) {
        drawing.addStroke(
          [
            DocumentPoint(100, 100.0 + 40 * k),
            DocumentPoint(900, 500.0 + 40 * k),
          ],
          rgb: 0xe83d48,
          width: 24,
        );
      }
      File('${dessins()}${_s}Dessin $i.edupaint')
        ..writeAsBytesSync(drawing.exportProject())
        ..setLastModifiedSync(DateTime.utc(2026, 11, i));
      drawing.dispose();
    }
    // One that nothing reads: it costs its card, and stops nothing.
    File('${dessins()}${_s}Abîmé.edupaint').writeAsBytesSync([1, 2, 3]);
    var studio = await start(tester);
    expect(cards(), 0);
    await until(tester, () => cards() == 30, what: 'thirty cards');
    await rest(tester);
    expect(drawings(), hasLength(31), reason: 'every file is still there');

    await openAlbum(studio);
    expect(cardsShown(), findsNWidgets(24));
    expect(find.text('Dessin 30'), findsOneWidget);
    expect(find.text('Dessin 1'), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('galleryMore')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('galleryMore')));
    await rest(tester);
    expect(cardsShown(), findsNWidgets(30));
    expect(find.byKey(const Key('galleryMore')), findsNothing);
    // The oldest one opens like any other.
    await tester.ensureVisible(find.text('Dessin 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dessin 1'));
    await until(
      tester,
      () => idle(tester) && drawingCaption(tester).contains('2 éléments'),
      what: 'the oldest drawing',
    );
    expect(tester.takeException(), isNull);
    await studio.finish();
  }, skip: !available);

  testWidgets('a removed drawing leaves the album, waits, and comes back', (
    tester,
  ) async {
    final studio = await start(tester);
    await trait(studio, 200);
    await save(studio);
    await until(tester, () => cards() == 1, what: 'its card');
    await openAlbum(studio);
    expect(find.byKey(const Key('galleryRemoved')), findsNothing);
    final forget = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('gallery-forget-'),
    );
    await tester.tap(forget);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Il quitte la galerie sans être effacé : tu le retrouveras dans « Dessins retirés ».',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('confirmGalleryForget')));
    await rest(tester);
    await tester.pumpAndSettle();
    expect(cardsShown(), findsNothing);
    expect(find.byKey(const Key('galleryEmpty')), findsOneWidget);
    expect(drawings(), ['Mon dessin.edupaint']);

    await tester.tap(find.byKey(const Key('galleryRemoved')));
    await rest(tester);
    expect(cardsShown(), findsOneWidget);
    expect(find.byKey(const Key('gallerySlideshow')), findsNothing);
    await tester.tap(find.text('Remettre'));
    await rest(tester);
    await tester.pumpAndSettle();
    // Nothing more is out: the album itself is shown again.
    expect(forget, findsOneWidget);
    expect(find.byKey(const Key('galleryRemoved')), findsNothing);
    expect(cardsShown(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await studio.finish();
  }, skip: !available);

  testWidgets(
    'a drawing cut short, found without a card copy, gives what it holds',
    (tester) async {
      final drawing = RustDocument();
      drawing.addStroke(
        const [DocumentPoint(100, 100), DocumentPoint(900, 500)],
        rgb: 0xe83d48,
        width: 24,
      );
      drawing.addLayer();
      drawing.addStroke(
        const [DocumentPoint(100, 500), DocumentPoint(900, 100)],
        rgb: 0x3370d1,
        width: 24,
      );
      final whole = drawing.exportProject();
      drawing.dispose();
      Directory(dessins()).createSync(recursive: true);
      final file = File('${dessins()}${_s}La mer.edupaint')
        ..writeAsBytesSync(whole);
      final studio = await start(tester);
      await until(tester, () => cards() == 1, what: 'its card');
      await rest(tester);
      file.writeAsBytesSync(whole.sublist(0, whole.length - 12));
      await openAlbum(studio);
      await tester.tap(cardsShown());
      await until(
        tester,
        () => find.byKey(const Key('rescueDialog')).evaluate().isNotEmpty,
        what: 'the question about what is left',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('un calque'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirmRescue')));
      await until(tester, () => idle(tester), what: 'opened');
      await tester.pumpAndSettle();
      studio.expectCount(1);
      expect(studio.isDirty, isTrue);
      // Saved, it takes a name of its own: the damaged file stays.
      await save(studio);
      expect(drawings(), ['La mer.edupaint', 'Mon dessin.edupaint']);
      expect(file.lengthSync(), whole.length - 12);
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );
}

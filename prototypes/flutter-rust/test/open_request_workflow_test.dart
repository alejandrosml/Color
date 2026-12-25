// SPDX-License-Identifier: MIT
// A drawing that the system asks Color to open (Color 1.5): a double-click in
// the Finder, a touch in Files. Real Rust documents; the files are in memory,
// except for the copy that joins Color's own folder.
import 'dart:async';
import 'dart:io';

import 'package:edupaint_flutter_study/desktop_menu.dart';
import 'package:edupaint_flutter_study/galets.dart';
import 'package:edupaint_flutter_study/open_requests.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/studio_files.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_files.dart';
import 'support/memory_gallery.dart';
import 'support/studio_driver.dart';

/// A drawing of [count] rectangles, as a file holds it.
Uint8List _drawing(int count) {
  final document = RustDocument(width: 1200, height: 800);
  try {
    for (var index = 0; index < count; index++) {
      document.addShape(
        VectorKind.rectangle,
        DocumentPoint(100.0 + index * 40, 100),
        DocumentPoint(200.0 + index * 40, 300),
        rgb: 0x3370d1,
        width: 6,
      );
    }
    return document.exportProject();
  } finally {
    document.dispose();
  }
}

/// What puts a copy in Color's folder, in memory: the workflow is tried
/// here, the real folder further down.
class _TabletFiles extends MemoryFiles {
  final takenIn = <String>[];

  @override
  Future<String> takeIn(String path) async {
    takenIn.add(path);
    final kept = '/documents/Dessins/${StudioFiles.fileName(path)}';
    projects[kept] = projects.remove(path)!;
    return kept;
  }
}

/// Lets the studio work until [done]: the drawing is read by a real worker.
Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var attempt = 0; attempt < 400 && !done(); attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
  }
  expect(done(), isTrue);
  await tester.pumpAndSettle();
}

/// A drawing of [count] elements is on the sheet, and the studio is free.
Future<void> _opened(WidgetTester tester, int count) => _until(tester, () {
  final menu = tester.widget<EduPaintDesktopMenu>(
    find.byType(EduPaintDesktopMenu),
  );
  final drawing = tester.widget<GaletButton>(
    find.byKey(const Key('myDrawing')),
  );
  return menu.onSave != null &&
      drawing.label.contains(': $count élément${count > 1 ? 's' : ''} · ');
});

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  test('a request says where the drawing is, or is no request', () {
    final request = OpenRequest.of({'path': '/d/a.edupaint', 'copy': true})!;
    expect((request.path, request.copy), ('/d/a.edupaint', true));
    expect(OpenRequest.of({'path': '/d/a.edupaint'})!.copy, isFalse);
    for (final strange in [
      null,
      'a.edupaint',
      <Object?>[],
      <String, Object?>{},
      {'path': ''},
      {'path': 3},
    ]) {
      expect(OpenRequest.of(strange), isNull);
    }
  });

  testWidgets('a double-click opens the drawing, saved again in its file', (
    tester,
  ) async {
    const path = '/bureau/La mer.edupaint';
    final requests = StreamController<OpenRequest>();
    addTearDown(requests.close);
    final files = MemoryFiles()..projects[path] = _drawing(2);
    // Asked for before the studio is there, as when it opens Color.
    requests.add(const OpenRequest(path));
    final studio = StudioDriver(
      tester,
      files: files,
      openRequests: () => requests.stream,
    );
    await studio.start(settles: false);
    await _opened(tester, 2);
    expect(studio.isDirty, isFalse);
    expect(await drawingStatus(tester), contains('La mer.edupaint'));
    await studio.tap('tool-rectangle');
    await studio.drag(studio.at(600, 500), studio.at(800, 700));
    await studio.tap('saveProject');
    await tester.pumpAndSettle();
    expect(files.saveDialogCount, 0);
    expect(files.projects.keys, [path]);
    await studio.finish();
  }, skip: !available);

  testWidgets(
    'it asks about the drawing on the sheet, and waits for what is open',
    (tester) async {
      const path = '/bureau/La mer.edupaint';
      final requests = StreamController<OpenRequest>();
      addTearDown(requests.close);
      final files = MemoryFiles()..projects[path] = _drawing(3);
      final studio = StudioDriver(
        tester,
        files: files,
        openRequests: () => requests.stream,
      );
      await studio.start();
      await studio.tap('tool-rectangle');
      await studio.drag(studio.at(200, 200), studio.at(400, 400));
      studio.expectCount(1);

      // A dialog is open: nothing comes over it.
      await studio.tap('newProject');
      expect(find.byKey(const Key('newSheetDialog')), findsOneWidget);
      requests.add(const OpenRequest(path));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const Key('newSheetDialog')), findsOneWidget);
      studio.expectCount(1);
      await tester.tap(find.byKey(const Key('cancelNewSheet')));

      // The drawing on the sheet is not saved: the usual question.
      await _until(
        tester,
        () => find.byKey(const Key('saveChanges')).evaluate().isNotEmpty,
      );
      studio.expectCount(1);
      await tester.tap(find.byKey(const Key('discardChanges')));
      await _opened(tester, 3);
      expect(await drawingStatus(tester), contains('La mer.edupaint'));
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets('it opens even where the interface has no « Ouvrir »', (
    tester,
  ) async {
    const path = '/bureau/La mer.edupaint';
    final requests = StreamController<OpenRequest>();
    addTearDown(requests.close);
    final files = MemoryFiles()..projects[path] = _drawing(1);
    final studio = StudioDriver(
      tester,
      files: files,
      options: StudioOptionsStore.memory(
        const StudioOptions(level: InterfaceLevel.toddler),
      ),
      openRequests: () => requests.stream,
    );
    await studio.start();
    requests.add(const OpenRequest(path));
    await _opened(tester, 1);
    await studio.finish();
  }, skip: !available);

  testWidgets('a file that is not a drawing leaves the sheet as it was', (
    tester,
  ) async {
    final requests = StreamController<OpenRequest>();
    addTearDown(requests.close);
    final files = MemoryFiles()
      ..projects['/x.edupaint'] = Uint8List.fromList('rien'.codeUnits);
    final studio = StudioDriver(
      tester,
      files: files,
      openRequests: () => requests.stream,
    );
    await studio.start();
    requests.add(const OpenRequest('/x.edupaint'));
    await _until(
      tester,
      () => find.byKey(const Key('problemMessage')).evaluate().isNotEmpty,
    );
    studio.expectCount(0);
    await studio.finish();
  }, skip: !available);

  testWidgets(
    'on an iPad a drawing received joins the others, then opens there',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        const received = '/tmp/color-inbox/1/Le chat.edupaint';
        final requests = StreamController<OpenRequest>();
        addTearDown(requests.close);
        final files = _TabletFiles()..projects[received] = _drawing(4);
        final studio = StudioDriver(
          tester,
          files: files,
          gallery: MemoryGallery(ownDrawings: Directory('/documents/Dessins')),
          openRequests: () => requests.stream,
        );
        await studio.start();
        requests.add(const OpenRequest(received, copy: true));
        await _opened(tester, 4);
        expect(files.takenIn, [received]);
        expect(files.projects.keys, ['/documents/Dessins/Le chat.edupaint']);
        expect(await drawingStatus(tester), contains('Le chat.edupaint'));
        expect(studio.isDirty, isFalse);
        await studio.finish();
        await tester.pump(const Duration(seconds: 3));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
    skip: !available,
  );

  test('a received drawing never takes the place of another', () async {
    final folder = await Directory.systemTemp.createTemp('color-recu-');
    addTearDown(() => folder.delete(recursive: true));
    final s = Platform.pathSeparator;
    final documents = Directory('${folder.path}${s}documents')..createSync();
    final files = StudioFiles(
      mobile: true,
      documentsDirectory: () async => documents.path,
    );
    final kept = <String>[];
    for (final content in [1, 2]) {
      final inbox = Directory('${folder.path}${s}boite$content')..createSync();
      final copy = File('${inbox.path}${s}Le chat.edupaint')
        ..writeAsBytesSync([content]);
      kept.add(await files.takeIn(copy.path));
      expect(copy.existsSync(), isFalse);
    }
    expect(kept, [
      '${documents.path}${s}Dessins${s}Le chat.edupaint',
      '${documents.path}${s}Dessins${s}Le chat 2.edupaint',
    ]);
    expect(
      [for (final path in kept) File(path).readAsBytesSync().single],
      [1, 2],
    );
  });

  test('on Windows and Linux, the drawing is among the words of the start', () {
    expect(requestOfArguments(const []), isNull);
    expect(requestOfArguments(const ['--verbose-logging']), isNull);
    final request = requestOfArguments(const ['--x', 'Mon dessin.edupaint'])!;
    expect(request.path, endsWith('Mon dessin.edupaint'));
    expect(File(request.path).isAbsolute, isTrue);
    expect(request.copy, isFalse, reason: 'it is saved in its own place');
  });
}

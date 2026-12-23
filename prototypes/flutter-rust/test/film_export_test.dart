// SPDX-License-Identifier: MIT
// « Emporter le film » (Color 1.5): the film of a real drawing, made by the
// real core, read back by the engine of Flutter, which knows nothing of how
// it was written.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:edupaint_flutter_study/film_export.dart';
import 'package:edupaint_flutter_study/studio_files.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/memory_files.dart';
import 'support/studio_driver.dart';

class _Files extends MemoryFiles {
  _Files(this.folder, {this.kind = FilmKind.gif});
  final Directory folder;
  final FilmKind kind;
  String? asked;

  String get film => '${folder.path}/film${kind.extension}';

  @override
  FilmKind get filmKind => kind;
  @override
  Future<String?> chooseFilm(FilmKind kind, {String? currentPath}) async {
    asked = currentPath;
    return film;
  }

  @override
  Future<String> draftFor(String path) async => '${folder.path}/essai';
  @override
  Future<void> dropDraft(String draft) async {
    final file = File(draft);
    if (file.existsSync()) file.deleteSync();
  }
}

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  Finder key(String name) => find.byKey(Key(name));

  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('color-film-'));
  tearDown(() => folder.deleteSync(recursive: true));

  Future<void> untilSaid(WidgetTester tester) async {
    for (
      var turn = 0;
      turn < 6000 && key('galetNotice').evaluate().isEmpty;
      turn++
    ) {
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
    }
    await tester.pump();
  }

  testWidgets(
    'the film of a drawing: from the white sheet to the whole drawing',
    (tester) async {
      final files = _Files(folder);
      final studio = StudioDriver(tester, files: files);
      await studio.start(size: const Size(1280, 800));
      await studio.tap('color-e83d48');
      await studio.drag(studio.at(200, 200), studio.at(700, 200));
      await studio.tap('tool-stamp');
      await studio.click(studio.at(800, 500));
      final before = await studio.svg();
      await studio.tap('replayDrawing');
      await tester.tap(key('takeFilm'));
      await untilSaid(tester);
      expect(
        find.text('Ton film est prêt : c’est une image qui bouge.'),
        findsOneWidget,
      );
      // Nothing of the drawing changed, and the draft is gone.
      expect(await studio.svg(), before);
      expect(folder.listSync().map((f) => f.uri.pathSegments.last), [
        'film.gif',
      ]);
      final bytes = File(files.film).readAsBytesSync();
      if (Platform.environment['COLOR_FILM_DIR'] case final String keep) {
        File('$keep/film.gif').writeAsBytesSync(bytes);
      }
      expect(bytes.length, lessThan(200 * 1024));
      final (frames, first, last, stays) = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(bytes);
        Future<int Function(double, double)> read(ui.FrameInfo frame) async {
          final image = frame.image;
          final data = (await image.toByteData())!;
          final (width, height) = (image.width, image.height);
          expect((width, height), (720, 480));
          image.dispose();
          return (double x, double y) {
            final at =
                ((y * height / 800).floor() * width +
                    (x * width / 1200).floor()) *
                4;
            return data.getUint8(at) << 16 |
                data.getUint8(at + 1) << 8 |
                data.getUint8(at + 2);
          };
        }

        int Function(double, double)? first;
        late int Function(double, double) last;
        var stays = Duration.zero;
        for (var index = 0; index < codec.frameCount; index++) {
          final frame = await codec.getNextFrame();
          stays = frame.duration;
          last = await read(frame);
          first ??= last;
        }
        final count = codec.frameCount;
        expect(codec.repetitionCount, -1, reason: 'again and again');
        codec.dispose();
        return (count, first!, last, stays);
      }))!;
      // A second and more of film, twelve pictures a second.
      expect(frames, inInclusiveRange(8, 40));
      expect(first(450, 200), 0xffffff);
      expect(last(450, 200), 0xe83d48);
      expect(last(450, 260), 0xffffff);
      expect(stays, filmAfter);
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets('a video is made by the system, picture by picture', (
    tester,
  ) async {
    const channel = MethodChannel('org.edupaint/film');
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'finish') {
        File('${folder.path}/essai').writeAsBytesSync([1, 2, 3]);
      }
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final files = _Files(folder, kind: FilmKind.video);
    final studio = StudioDriver(tester, files: files);
    await studio.start(size: const Size(1280, 800));
    await studio.drag(studio.at(200, 200), studio.at(300, 200));
    await studio.tap('replayDrawing');
    await tester.tap(key('takeFilm'));
    await untilSaid(tester);
    expect(find.text('Ton film est prêt : c’est une vidéo.'), findsOneWidget);
    expect(calls.first.method, 'begin');
    expect(calls.first.arguments['width'], 1200);
    expect(calls.first.arguments['height'], 800);
    expect(calls.last.method, 'finish');
    final added = calls.where((call) => call.method == 'add').toList();
    expect(added.length, greaterThan(5));
    for (final picture in added) {
      expect(picture.arguments['rgba'], hasLength(1200 * 800 * 4));
    }
    expect(added.last.arguments['milliseconds'], filmAfter.inMilliseconds);
    expect(File(files.film).readAsBytesSync(), [1, 2, 3]);
    await studio.finish();
  }, skip: !available);

  testWidgets('a video that fails is said, and leaves nothing behind', (
    tester,
  ) async {
    const channel = MethodChannel('org.edupaint/film');
    final messenger = tester.binding.defaultBinaryMessenger;
    var abandoned = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'abandon') abandoned++;
      return call.method != 'add';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final files = _Files(folder, kind: FilmKind.video);
    final studio = StudioDriver(tester, files: files);
    await studio.start(size: const Size(1280, 800));
    await studio.drag(studio.at(200, 200), studio.at(300, 200));
    await studio.tap('replayDrawing');
    await tester.tap(key('takeFilm'));
    await untilSaid(tester);
    expect(find.text('Le film n’a pas pu être préparé.'), findsOneWidget);
    expect(abandoned, 1);
    expect(folder.listSync(), isEmpty);
    // The studio draws again.
    await studio.drag(studio.at(200, 400), studio.at(300, 400));
    studio.expectCount(2);
    await studio.finish();
  }, skip: !available);

  testWidgets('an interface that exports nothing does not offer it', (
    tester,
  ) async {
    final store = StudioOptionsStore.memory(
      const StudioOptions(level: InterfaceLevel.child),
    );
    addTearDown(store.dispose);
    final studio = StudioDriver(tester, options: store);
    await studio.start(size: const Size(1280, 800));
    await studio.drag(studio.at(200, 200), studio.at(300, 200));
    await studio.tap('replayDrawing');
    expect(key('takeFilm'), findsNothing);
    await studio.tap('closeReplay');
    await studio.finish();
  }, skip: !available);

  test('on a tablet the film waits for the panel of the system', () async {
    final handed = <(String, String, String)>[];
    final files = StudioFiles(
      mobile: true,
      outboxDirectory: () async => folder.path,
      handOver: (path, name, mime) async {
        handed.add((path, name, mime));
        expect(File(path).existsSync(), isTrue);
        return 'Mon film.mp4';
      },
    );
    final path = (await files.chooseFilm(FilmKind.video))!;
    expect(await files.draftFor(path), path);
    File(path).writeAsBytesSync([1]);
    await files.deliver(path, path, FilmKind.video.mime);
    expect(handed.single.$2, 'Mon dessin.mp4');
    expect(handed.single.$3, 'video/mp4');
    expect(files.shownPath(path), 'Mon film.mp4');
    expect(File(path).existsSync(), isFalse);
    await files.dropDraft(path);
  });

  test('what an end of Color left in the outbox goes the next day', () async {
    final files = StudioFiles(
      mobile: true,
      outboxDirectory: () async => folder.path,
    );
    final path = (await files.chooseFilm(FilmKind.video))!;
    final old = File('${File(path).parent.path}/vieux.mp4')
      ..writeAsBytesSync([1])
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    final recent = File('${File(path).parent.path}/recent.mp4')
      ..writeAsBytesSync([1]);
    await files.chooseFilm(FilmKind.video);
    expect(old.existsSync(), isFalse);
    expect(recent.existsSync(), isTrue);
  });
}

// SPDX-License-Identifier: MIT
// The drawings of a tablet or a telephone, in Color's own folder: an update
// moves that folder, the album shows every drawing in it, and a card that is
// removed can come back (Color 1.4.1). Real folders; bytes are opaque.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:edupaint_flutter_study/gallery_storage.dart';
import 'package:edupaint_flutter_study/own_drawings.dart';
import 'package:edupaint_flutter_study/studio_files.dart';
import 'package:flutter_test/flutter_test.dart';

final _s = Platform.pathSeparator;

void main() {
  late Directory root;

  // The container of the application, which the system renames at each
  // update; the files in it follow.
  late Directory container;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('color-own-drawings-');
    container = await Directory('${root.path}${_s}AAAA').create();
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  var updates = 0;
  Future<void> update() async {
    container = await container.rename('${root.path}${_s}BBBB${updates++}');
  }

  StudioFiles files() => StudioFiles(
    mobile: true,
    documentsDirectory: () async => '${container.path}${_s}Documents',
  );

  Directory album() => Directory('${container.path}${_s}Support${_s}gallery');

  // A new start of Color: the folders are asked again.
  Future<GalleryStorage> gallery({int maxEntries = 24}) async => GalleryStorage(
    directory: album(),
    ownDrawings: await files().ownDrawingsHere(),
    maxEntries: maxEntries,
  );

  // The album of Color 1.4.0, which kept full paths.
  GalleryStorage before() => GalleryStorage(directory: album());

  final picture = Uint8List.fromList(List.filled(40, 7));

  Future<void> remember(
    GalleryStorage storage,
    String path,
    List<int> project, {
    DateTime? at,
    bool ifAbsent = false,
  }) => storage.remember(
    sourcePath: path,
    name: StudioFiles.fileName(path),
    project: Uint8List.fromList(project),
    thumbnailPng: picture,
    width: 1200,
    height: 800,
    elementCount: 3,
    savedAt: at,
    ifAbsent: ifAbsent,
  );

  // What « Enregistrer » does: the place, the file, the card.
  Future<String> save(
    GalleryStorage storage,
    List<int> project, {
    String? current,
    DateTime? at,
  }) async {
    final path = (await files().chooseSave(currentPath: current))!;
    await File(path).writeAsBytes(project);
    await remember(storage, path, project, at: at);
    return path;
  }

  List<String> names(Iterable<GalleryEntry> entries) => [
    for (final entry in entries) entry.name,
  ];

  int cards() =>
      album().listSync().where((item) => item.path.endsWith('.card')).length;

  test('a drawing is named by its name in the folder, wherever that is', () {
    final drawings = OwnDrawings(
      Directory('/var/mobile/Containers/Data/Application/BB/Documents/Dessins'),
    );
    const here =
        '/var/mobile/Containers/Data/Application/BB/Documents/Dessins/La mer.edupaint';
    for (final path in [
      here,
      '/var/mobile/Containers/Data/Application/AA/Documents/Dessins/La mer.edupaint',
      '/private/var/mobile/Containers/Data/Application/BB/Documents/Dessins/La mer.edupaint',
    ]) {
      expect(drawings.nameOf(path), 'La mer.edupaint');
      expect(drawings.kept(path), 'color:dessins/La mer.edupaint');
      expect(drawings.found(path).replaceAll(r'\', '/'), endsWith(here));
      expect(drawings.found(drawings.kept(path)), drawings.found(path));
    }
    // Anywhere else, a path is only itself.
    for (final path in [
      '/tmp/Inbox/La mer.edupaint',
      '/Users/a/Dessins/La mer.edupaint',
      '/a/Documents/Dessins/loin/La mer.edupaint',
      'La mer.edupaint',
      '',
    ]) {
      expect(drawings.nameOf(path), isNull, reason: path);
      expect(drawings.kept(path), path);
      expect(drawings.found(path), path);
    }
    // What is written down never leads out of the folder.
    for (final kept in [
      'color:dessins/',
      'color:dessins/..',
      'color:dessins/../recovery.edupaint',
      'color:dessins/a/b.edupaint',
    ]) {
      expect(drawings.found(kept), kept);
    }
  });

  test(
    'saved, updated, reopened, saved again: one drawing, one card',
    () async {
      final first = await save(await gallery(), [1, 1, 1]);
      for (final round in [2, 3]) {
        await update();
        expect(File(first).existsSync(), isFalse, reason: 'its path is dead');
        final storage = await gallery();
        final entry = (await storage.list()).single;
        expect(await File(entry.sourcePath).readAsBytes(), hasLength(3));
        expect(entry.sourcePath, startsWith(container.absolute.path));
        final again = await save(storage, [
          round,
          round,
          round,
        ], current: entry.sourcePath);
        expect(again, entry.sourcePath, reason: 'the same file');
        expect(await storage.list(), hasLength(1));
        expect(await storage.readCopy(entry), [round, round, round]);
      }
      expect(
        Directory('${container.path}${_s}Documents${_s}Dessins').listSync(),
        hasLength(1),
      );
    },
  );

  test(
    'the cards of Color 1.4.0 find their drawings at the first start',
    () async {
      final old = before();
      final path = (await files().chooseSave())!;
      await File(path).writeAsBytes([5, 5]);
      // Saved before one update, and again after another: 1.4.0 made two
      // cards when it still found the file, both of the same drawing.
      await remember(old, path, [4, 4], at: DateTime.utc(2026, 12));
      await update();
      final (name, moved) = (
        StudioFiles.fileName(path),
        (await files().ownDrawings()).path,
      );
      await remember(before(), '$moved$_s$name', [
        5,
        5,
      ], at: DateTime.utc(2026, 12, 5));
      // A drawing too large for a copy: 1.4.0 could not open it any more.
      await File('$moved${_s}Photo.edupaint').writeAsBytes([9]);
      await remember(
        GalleryStorage(directory: album(), maxCopyBytes: 1),
        '$moved${_s}Photo.edupaint',
        [9, 9],
        at: DateTime.utc(2026, 12, 6),
      );
      expect(cards(), 3);
      await update();

      final storage = await gallery();
      final entries = await storage.list();
      expect(names(entries), ['Photo.edupaint', name]);
      for (final entry in entries) {
        expect(File(entry.sourcePath).existsSync(), isTrue);
      }
      expect(await storage.readCopy(entries.last), [
        5,
        5,
      ], reason: 'the newest');
      expect(await storage.readThumbnail(entries.first), picture);
      expect(entries.last.savedAt, DateTime.utc(2026, 12, 5));
      // Written again under the name of the drawing: once and for all.
      expect(cards(), 2);
      await update();
      expect(names(await (await gallery()).list()), ['Photo.edupaint', name]);
      expect(await storage.uncarded(), isEmpty);
    },
  );

  test('a file saved elsewhere keeps its own card and its own path', () async {
    final storage = await gallery();
    await remember(storage, '/ailleurs/La mer.edupaint', [1]);
    await update();
    final entry = (await (await gallery()).list()).single;
    expect(entry.sourcePath, '/ailleurs/La mer.edupaint');
    expect(entry.id, GalleryStorage.idFor('/ailleurs/La mer.edupaint'));
  });

  test(
    'every drawing of the folder stays in the album, however many',
    () async {
      final storage = await gallery();
      for (var i = 0; i < 40; i++) {
        await save(storage, [i], at: DateTime.utc(2026, 12, 1, 0, i));
      }
      final entries = await storage.list();
      expect(entries, hasLength(40));
      expect(entries.last.name, 'Mon dessin.edupaint');
      // What is saved elsewhere is still bounded.
      for (var i = 0; i < 30; i++) {
        await remember(storage, '/ailleurs/$i.edupaint', [
          i,
        ], at: DateTime.utc(2026, 11, 1, 0, i));
      }
      expect(await storage.list(), hasLength(40 + 24));
      expect(cards(), 40 + 24);
    },
  );

  test('a drawing without a card is found, the latest first', () async {
    final storage = await gallery();
    final known = await save(storage, [1]);
    final folder = File(known).parent.path;
    Future<File> put(String name, DateTime at) async {
      final file = File('$folder$_s$name');
      await file.writeAsBytes([1, 2]);
      await file.setLastModified(at);
      return file;
    }

    await put('Ancien.edupaint', DateTime.utc(2026, 1, 1));
    await put('Récent.EDUPAINT', DateTime.utc(2026, 6, 1));
    await put('Notes.txt', DateTime.utc(2026, 6, 1));
    await put('.edupaint', DateTime.utc(2026, 6, 1));
    await put('.caché.edupaint', DateTime.utc(2026, 6, 1));
    final orphan = await put(
      '.edupaint-${'ab' * 16}.tmp',
      DateTime.utc(2026, 1, 1),
    );
    final writing = await put('.edupaint-${'cd' * 16}.tmp', DateTime.now());
    await Directory('$folder${_s}Dossier.edupaint').create();

    final found = await storage.uncarded();
    expect(
      [for (final drawing in found) drawing.name],
      ['Récent.EDUPAINT', 'Ancien.edupaint'],
    );
    expect(found.last.savedAt.toUtc(), DateTime.utc(2026, 1, 1));
    // A save that the system cut short left its file: it goes, later.
    expect(orphan.existsSync(), isFalse);
    expect(writing.existsSync(), isTrue);

    for (final drawing in found) {
      await remember(
        storage,
        drawing.path,
        const [],
        at: drawing.savedAt,
        ifAbsent: true,
      );
    }
    expect(await storage.uncarded(), isEmpty);
    expect(names(await storage.list()), [
      'Mon dessin.edupaint',
      'Récent.EDUPAINT',
      'Ancien.edupaint',
    ]);
    expect((await storage.list()).last.hasCopy, isFalse);
  });

  test(
    'a card made for a file found alone never replaces that of a save',
    () async {
      final storage = await gallery();
      final path = await save(storage, [8, 8], at: DateTime.utc(2026, 12, 3));
      await remember(
        storage,
        path,
        const [],
        at: DateTime.utc(2026),
        ifAbsent: true,
      );
      var entry = (await storage.list()).single;
      expect(entry.savedAt, DateTime.utc(2026, 12, 3));
      expect(await storage.readCopy(entry), [8, 8]);
      // The same when both wait together.
      await Future.wait([
        remember(storage, path, [9, 9], at: DateTime.utc(2026, 12, 4)),
        remember(
          storage,
          path,
          const [],
          at: DateTime.utc(2026),
          ifAbsent: true,
        ),
      ]);
      entry = (await storage.list()).single;
      expect(await storage.readCopy(entry), [9, 9]);
    },
  );

  test('a removed drawing is not erased, and comes back', () async {
    final storage = await gallery();
    final kept = await save(storage, [1], at: DateTime.utc(2026, 12, 1));
    final out = await save(storage, [2], at: DateTime.utc(2026, 12, 2));
    await storage.forget((await storage.list()).first);
    expect(names(await storage.list()), [StudioFiles.fileName(kept)]);
    expect(names(await storage.listRemoved()), [StudioFiles.fileName(out)]);
    expect(await File(out).readAsBytes(), [2]);
    expect(await storage.uncarded(), isEmpty, reason: 'it does not come back');

    // It stays out after an update, with its picture.
    await update();
    final later = await gallery();
    final removed = (await later.listRemoved()).single;
    expect(removed.removed, isTrue);
    expect(await later.readThumbnail(removed), picture);
    expect(await later.list(), hasLength(1));

    await later.restore(removed);
    expect(await later.listRemoved(), isEmpty);
    final back = (await later.list()).first;
    expect(back.name, StudioFiles.fileName(out));
    expect(await File(back.sourcePath).readAsBytes(), [2]);

    // Saved again, a removed drawing is back by itself.
    await later.forget(back);
    await save(later, [3], current: back.sourcePath);
    expect(await later.list(), hasLength(2));
    expect(await later.listRemoved(), isEmpty);
  });

  test(
    'a removed drawing that an adult erased leaves nothing behind',
    () async {
      final storage = await gallery();
      final path = await save(storage, [1]);
      await storage.forget((await storage.list()).single);
      await File(path).delete();
      expect(await storage.listRemoved(), isEmpty);
      expect(await storage.list(), isEmpty);
      // The next save tidies its card away.
      await save(storage, [2], current: '/x/Autre.edupaint');
      expect(cards(), 1);
    },
  );

  test(
    'a card whose file is gone still gives its copy, and is removed for good',
    () async {
      final storage = await gallery();
      final path = await save(storage, [6, 6]);
      await File(path).delete();
      final entry = (await storage.list()).single;
      expect(await storage.readCopy(entry), [6, 6]);
      // « Enregistrer » puts it back where it was.
      expect(await files().chooseSave(currentPath: entry.sourcePath), path);
      await storage.forget(entry);
      expect(cards(), 0);
    },
  );

  test('on a computer nothing of this exists', () async {
    const computer = StudioFiles(mobile: false);
    expect(await computer.ownDrawingsHere(), isNull);
    final storage = before();
    final path = '${container.path}${_s}Documents${_s}Dessins${_s}a.edupaint';
    await File(path).create(recursive: true);
    await remember(storage, path, [1]);
    final entry = (await storage.list()).single;
    expect(entry.sourcePath, path);
    expect(entry.id, GalleryStorage.idFor(path));
    expect(await storage.uncarded(), isEmpty);
    await storage.forget(entry);
    expect(cards(), 0);
    expect(await storage.listRemoved(), isEmpty);
    expect(File(path).existsSync(), isTrue);
  });

  test('the description of a card says what it keeps', () async {
    final storage = await gallery();
    await save(storage, [1]);
    await storage.forget((await storage.list()).single);
    final file = album().listSync().whereType<File>().single;
    final bytes = await file.readAsBytes();
    final length = ByteData.sublistView(bytes).getUint32(12, Endian.little);
    final words = jsonDecode(
      utf8.decode(bytes.sublist(24, 24 + length)),
    ) as Map<String, Object?>;
    expect(words['path'], 'color:dessins/Mon dessin.edupaint');
    expect(words['removed'], isTrue);
    // Nothing of the device is written down.
    expect(
      utf8.decode(bytes.sublist(24, 24 + length)),
      isNot(contains(root.path)),
    );
  });
}

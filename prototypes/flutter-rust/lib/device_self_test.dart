// SPDX-License-Identifier: MIT
// The trial that the launchers of the Mac run inside the iPhone and iPad
// simulators and the Android emulators: is the core there, does a drawing go
// through its file and back, does a picture come out of it, do Color's
// folders take files, is a drawing still found after an update of Color, does
// a sound start. Compiled only into the builds of
// trial (--dart-define=COLOR_SELF_TEST=true); a build for the stores holds
// nothing of it.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'app_folders.dart';
import 'document_exports.dart';
import 'document_renderer.dart';
import 'film_export.dart';
import 'gallery_storage.dart';
import 'gallery_thumbnail.dart';
import 'language.dart';
import 'png_export.dart';
import 'replay_dialog.dart';
import 'rust_document.dart';
import 'studio_files.dart';
import 'studio_sounds.dart';
import 'voice.dart';

/// Whether this build is one of trial.
const deviceSelfTest = bool.fromEnvironment('COLOR_SELF_TEST');

/// The marker the launchers look for in the console of the device.
const selfTestMarker = 'COLOR-SELF-TEST';

/// The file of the results, in Color's own folder of the device.
const selfTestFile = 'color-essai.json';

/// What is checked so far: where the trial stopped, when it does not end.
const selfTestSteps = 'color-essai-etapes.json';

/// Runs every check, prints one line per check and a last line with all of
/// them in JSON, each after [selfTestMarker]. Never throws: a failed check
/// is a line that says so.
Future<Map<String, Object?>> runDeviceSelfTest() async {
  final results = <String, Object?>{};
  Future<void> tell(String name) async {
    try {
      final support = await applicationSupportFolder();
      await File('${support.path}${Platform.pathSeparator}$name')
          .writeAsString(jsonEncode(results));
    } catch (_) {
      // The lines of the console remain.
    }
  }

  Future<void> check(String name, Future<Object?> Function() run) async {
    try {
      // What the system never answers is a failure too, and the next checks
      // are made all the same.
      final detail = await run().timeout(const Duration(seconds: 90));
      results[name] = {'ok': true, 'detail': detail};
    } catch (error) {
      results[name] = {'ok': false, 'error': '$error'};
    }
    // ignore: avoid_print
    print('$selfTestMarker $name ${jsonEncode(results[name])}');
    await tell(selfTestSteps);
  }

  results['system'] =
      '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
  RustDocument? document;
  await check('core', () async {
    document = RustDocument();
    document!.addStroke(
      const [DocumentPoint(40, 60), DocumentPoint(400, 300)],
      rgb: 0x307eab,
      width: 14,
    );
    if (document!.count != 1) throw StateError('1 élément attendu');
    return 'library ${RustDocument.defaultLibraryPath}, ${document!.count} element';
  });
  await check('project', () async {
    final bytes = await prepareProjectBytes(document!);
    final reopened = RustDocument.fromProject(bytes);
    try {
      if (reopened.count != 1) {
        throw StateError('le projet relu a perdu le trait');
      }
    } finally {
      reopened.dispose();
    }
    return '${bytes.length} bytes';
  });
  await check('png', () async {
    final png = await exportDocumentPng(
      document!.visibleStrokes,
      width: document!.width,
      height: document!.height,
    );
    const signature = [0x89, 0x50, 0x4e, 0x47];
    for (var i = 0; i < signature.length; i++) {
      if (png[i] != signature[i]) throw StateError('pas une image PNG');
    }
    return '${png.length} bytes';
  });
  await check('folders', () async {
    final support = await applicationSupportFolder();
    final documents = await applicationDocumentsFolder();
    final temporary = await temporaryFolder();
    // The folders are where path_provider put them before 1.0.1 (P-01):
    // the drawings, the options and the copy of recovery of a person who
    // updates Color are there.
    final wrong = misplacedFolders(
      support: support.path,
      documents: documents.path,
      temporary: temporary.path,
    );
    if (wrong.isNotEmpty) throw StateError('dossiers déplacés : $wrong');
    final drawings = await const StudioFiles(mobile: true).ownDrawings();
    if (!drawings.path.startsWith(documents.path)) {
      throw StateError('les dessins sont hors des documents');
    }
    for (final folder in [drawings, temporary]) {
      final probe = File('${folder.path}/.essai-color');
      await probe.writeAsString('Color');
      final read = await probe.readAsString();
      await probe.delete();
      if (read != 'Color') throw StateError('fichier relu différent');
    }
    return {
      'support': support.path,
      'documents': documents.path,
      'temporary': temporary.path,
      'drawings': drawings.path,
    };
  });
  await check('update', () => _checkUpdate(document!));
  await check('sound', () async {
    // The core plays it where it has a player of its own (Android); 1 says
    // that the application plays it (iOS), which SystemSounds then asks.
    final answer = RustDocument.playSound(StudioSound.bravo.id);
    SystemSounds().play(StudioSound.click);
    return 'core answered $answer';
  });
  // « Color parle » and « Emporter le film » (Color 1.5): what only the
  // system can do. A simulator may have no voice: that is an answer too.
  await check('voice', () async {
    final voice = SystemVoice();
    // All at once: a simulator without its speech service answers none, and
    // each question waits ten seconds for it.
    final answers = await Future.wait(AppLanguage.values.map(voice.ready));
    final ready = [
      for (final language in AppLanguage.values)
        if (answers[language.index]) language.code,
    ];
    voice
      ..say('Color', AppLanguage.french)
      ..stop();
    return 'voices for $ready';
  });
  await check('film', () async {
    final kind = FilmKind.ofDevice;
    final file = File(
      '${(await temporaryFolder()).path}/essai${kind.extension}',
    );
    final elements = [
      for (final stroke in document!.visibleStrokes) RenderedElement(stroke),
    ];
    final pictures = FilmPictures(
      ReplayScene(
        width: document!.width,
        height: document!.height,
        paperRgb: document!.paperRgb,
        background: null,
        elements: elements,
        paintRank: [for (var i = 0; i < elements.length; i++) i],
      ),
      longest: 600,
    );
    final FilmMaker maker = kind == FilmKind.video
        ? await VideoMaker.begin(file.path, pictures.width, pictures.height)
        : GifMaker(file.path, pictures.width, pictures.height);
    try {
      if (!await makeFilm(
        pictures,
        maker,
        kind: kind,
        onProgress: (_) => true,
      )) {
        throw StateError('film arrêté');
      }
      final size = await file.length();
      if (size < 500) throw StateError('film de $size octets');
      return '${kind.name}, $size bytes';
    } finally {
      await maker.dispose();
      pictures.dispose();
      if (await file.exists()) await file.delete();
    }
  });
  document?.dispose();
  final passed = results.values.whereType<Map<String, Object?>>().every(
    (r) => r['ok'] == true,
  );
  results['passed'] = passed;
  // ignore: avoid_print
  print('$selfTestMarker RESULT ${jsonEncode(results)}');
  // The same, in a file of Color's own folder that the launcher reads from
  // the simulator or the emulator.
  await tell(selfTestFile);
  return results;
}

/// A drawing saved before an update of Color is found after it (Color
/// 1.4.1). The first start saves one, with a card as Color 1.4.0 wrote them:
/// by its full path. The launcher then installs Color again over itself, as
/// an update does; the next start must find the drawing by that card, and
/// save it in its place. Says whether the system moved the folder.
Future<Object?> _checkUpdate(RustDocument document) async {
  final support = await applicationSupportFolder();
  const files = StudioFiles(mobile: true);
  final note = File('${support.path}/color-essai-mise-a-jour.txt');
  final album = Directory('${support.path}/color-essai-galerie');
  final bytes = await prepareProjectBytes(document);
  if (!await note.exists()) {
    final path = (await files.chooseSave())!;
    await files.write(path, bytes);
    await GalleryStorage(directory: album).remember(
      sourcePath: path,
      name: StudioFiles.fileName(path),
      project: Uint8List(0),
      thumbnailPng: await renderThumbnail(
        document.visibleStrokes,
        width: document.width,
        height: document.height,
      ),
      width: document.width,
      height: document.height,
      elementCount: document.count,
    );
    await note.writeAsString(path);
    return {'saved': path};
  }
  final before = await note.readAsString();
  final cards = await GalleryStorage(
    directory: album,
    ownDrawings: await files.ownDrawingsHere(),
  ).list();
  if (cards.length != 1) throw StateError('${cards.length} cartes');
  final path = cards.single.sourcePath;
  final read = await files.read(path);
  if (read.length != bytes.length) throw StateError('un autre dessin');
  if (await files.chooseSave(currentPath: path) != path ||
      await files.chooseSave(currentPath: before) != path) {
    throw StateError('Enregistrer irait ailleurs');
  }
  return {'moved': path != before, 'before': before, 'found': path};
}

/// The folders of [support], [documents] and [temporary] that are not where
/// path_provider gave them on this system: on the iPhone and the iPad,
/// Library/Application Support, Documents and Library/Caches of the
/// container; on Android, files, app_flutter and cache of the application;
/// on the Mac, the same as on the iPhone with the identifier of Color after
/// Application Support and Caches. Elsewhere none is checked.
List<String> misplacedFolders({
  required String support,
  required String documents,
  required String temporary,
  String? system,
}) {
  final on = system ?? Platform.operatingSystem;
  bool under(String path, String parent) {
    final at = path.lastIndexOf('/');
    return at > 0 && path.substring(0, at).endsWith(parent);
  }

  final checks = switch (on) {
    'ios' => {
      'support': support.endsWith('/Library/Application Support'),
      'documents': documents.endsWith('/Documents'),
      'temporary': temporary.endsWith('/Library/Caches'),
    },
    'android' => {
      'support': support.endsWith('/files'),
      'documents': documents.endsWith('/app_flutter'),
      'temporary': temporary.endsWith('/cache'),
    },
    'macos' => {
      'support': under(support, '/Library/Application Support'),
      'documents': documents.endsWith('/Documents'),
      'temporary': under(temporary, '/Library/Caches'),
    },
    _ => <String, bool>{},
  };
  return [
    for (final MapEntry(:key, :value) in checks.entries)
      if (!value) key,
  ];
}

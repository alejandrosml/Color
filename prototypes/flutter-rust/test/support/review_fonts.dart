// SPDX-License-Identifier: MIT
// The fonts of the pictures made by the opt-in review and store tests: the
// application's own, and Roboto in place of the system's letters, so that
// every label is read, and measured, as on a real system.
import 'dart:io';

import 'package:edupaint_flutter_study/language.dart';
import 'package:flutter/services.dart';

/// Where Linux keeps a font that has every letter of the languages of Color.
const _wholeFont = '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc';

/// Loads them, and one for the letters that the fonts of Color do not have —
/// Russian, Japanese, Korean, Chinese —, where the machine has it: a real
/// device asks its system for them, but the test engine asks nobody, and
/// draws boxes in their place.
Future<void> loadReviewFonts() => _loaded ??= _load();

Future<void>? _loaded;

Future<void> _load() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot == null) {
    throw StateError('FLUTTER_ROOT is needed to find the interface fonts.');
  }
  final fonts = '$flutterRoot/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Roboto', [
    '$fonts/Roboto-Regular.ttf',
    '$fonts/Roboto-Medium.ttf',
    '$fonts/Roboto-Bold.ttf',
    '$fonts/Roboto-Black.ttf',
  ]);
  // Labels without an explicit family (the buttons of the top bar) ask the
  // engine for the system's default families; the test engine answers any
  // name it does not know with its box font. Give those names real glyphs,
  // the Apple ones included for pictures made as on iPhone, iPad and Mac.
  for (final family in const [
    'FlutterTest',
    'Ubuntu',
    'Cantarell',
    'DejaVu Sans',
    'Liberation Sans',
    'Arial',
    'Helvetica',
    'Helvetica Neue',
    '.AppleSystemUIFont',
    'CupertinoSystemText',
    'CupertinoSystemDisplay',
    'Segoe UI',
  ]) {
    await load(family, [
      '$fonts/Roboto-Regular.ttf',
      '$fonts/Roboto-Medium.ttf',
      '$fonts/Roboto-Bold.ttf',
    ]);
  }
  if (File(_wholeFont).existsSync()) {
    for (final language in AppLanguage.values) {
      // Russian is read in the fonts of the systems, given above. One name
      // of each list is enough, and the font is heavy: the first, since the
      // engine of the tests answers the others with its boxes.
      if (language == AppLanguage.russian) continue;
      for (final family in language.pack.fonts.take(1)) {
        await load(family, [_wholeFont]);
      }
    }
  }
  await load('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
  // The five fonts of the texts of a sheet, as pubspec.yaml names them.
  await load('ColorSans', ['fonts/DejaVuSans.ttf']);
  await load('ColorAtkinson', [
    'fonts/AtkinsonHyperlegible.ttf',
    'fonts/AtkinsonHyperlegible-Bold.ttf',
  ]);
  await load('ColorComic', ['fonts/ComicNeue.ttf']);
  await load('ColorFredoka', ['fonts/Fredoka.ttf']);
  await load('ColorPlaywrite', ['fonts/PlaywriteFRTrad.ttf']);
}

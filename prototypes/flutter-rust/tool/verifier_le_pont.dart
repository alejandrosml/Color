// SPDX-License-Identifier: MIT
// The bridge between Dart and the core, tried with the real library and
// without Flutter: what the recipes of the five systems run before the tests
// of the interface.
//
//   dart run tool/verifier_le_pont.dart --self-test /path/to/the/library
import 'dart:io';
import 'dart:typed_data';

import 'package:edupaint_flutter_study/rust_document.dart';

/// Run with the real dylib: dart run tool/verifier_le_pont.dart --self-test /path/to/lib.
/// Throws on failure even when assertions are disabled. Opens no GUI.
void main(List<String> arguments) {
  if (arguments.isEmpty || arguments.first != '--self-test') {
    stdout.writeln(
      'Usage: dart run tool/verifier_le_pont.dart --self-test [library-path]',
    );
    exitCode = 64;
    return;
  }
  void check(bool value, String description) {
    if (!value) throw StateError('FAIL: $description');
  }

  final document = RustDocument(
    libraryPath: arguments.length > 1 ? arguments[1] : null,
  );
  try {
    check(
      document.width == 1200 && document.height == 800 && document.count == 0,
      'empty document',
    );
    document.addStroke(
      const [DocumentPoint(10, 20), DocumentPoint(300, 180)],
      rgb: 0x307eab,
      width: 12,
    );
    final snapshot = document.strokes;
    final svg = document.exportSvg();
    check(
      document.count == 1 && snapshot.single.points.last.x == 300,
      'FFI point buffers',
    );
    check(
      svg.contains('0 0 1200 800') && svg.contains('#307eab'),
      'SVG ownership and content',
    );
    check(document.undo() && document.count == 0 && document.canRedo, 'undo');
    check(snapshot.single.points.last.y == 180, 'detached Dart snapshot');
    check(document.redo() && document.exportSvg() == svg, 'redo preserves SVG');
    var rejected = false;
    try {
      // A finite value deliberately outside Rust's width limit reaches the ABI.
      document.addStroke(const [DocumentPoint(10, 20)], rgb: 0, width: 600);
    } on RustCoreException catch (error) {
      rejected = error.code == -1;
    }
    check(
      rejected && document.exportSvg() == svg,
      'native rejection leaves document intact',
    );
    document.undo();
    document.addStroke(const [DocumentPoint(80, 90)], rgb: 0xff0000, width: 4);
    check(
      !document.canRedo && document.exportSvg().contains('<circle'),
      'branch history and single point',
    );

    final libraryPath = arguments.length > 1 ? arguments[1] : null;
    // What uses no document: the pictures read from SVG, the sounds and the
    // notices of the libraries. A core compiled by rustc alone has none of
    // the first: the application needs the one cargo builds.
    final catalogue = RustDocument.readArtCatalog(libraryPath: libraryPath);
    check(
      catalogue.contains('P options 64 64\n') &&
          catalogue.contains('P film 64 64\n'),
      'pictures of the interface, as their SVG files draw them',
    );
    // The core of the stores reads no SVG and carries no library (R-01 of
    // the retrospective of October 2026); the core of the tests reads SVG
    // with usvg, and carries its notices.
    final notices = RustDocument.thirdPartyNotices(libraryPath: libraryPath);
    final readsSvg = notices.contains('\nusvg\n\nusvg ');
    final described = RustDocument.describeSvg(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
      '<rect width="4" height="4" fill="#ff0000"/></svg>',
      libraryPath: libraryPath,
    );
    check(
      readsSvg
          ? described != null &&
                described.startsWith('P - 10 10\n') &&
                described.contains('#ff0000ff')
          : described == null,
      readsSvg
          ? 'an SVG text is described'
          : 'a core of the stores reads no SVG',
    );
    check(
      RustDocument.describeSvg('<svg', libraryPath: libraryPath) == null,
      'a damaged SVG is refused',
    );
    final pages = RustDocument.readPageCatalog(libraryPath: libraryPath);
    check(
      pages.startsWith('T 0 ') && pages.contains(' La fus%C3%A9e\n'),
      'colouring pages and their titles',
    );
    final coloured = RustDocument.fromPage(0, libraryPath: libraryPath);
    try {
      check(
        coloured.count > 3 &&
            !coloured.canUndo &&
            coloured.layers.map((layer) => layer.locked).join(',') ==
                'true,false,true' &&
            !coloured.isLockedLayer(coloured.activeLayer) &&
            coloured.unlockedPaintOrder.isEmpty &&
            coloured.exportProject()[8] == 6 &&
            coloured.exportLegacyProject()?[8] == 5,
        'a colouring page makes its own document, locked, with nothing to undo',
      );
      var pageKept = false;
      try {
        coloured.removeObject(0);
      } on RustCoreException catch (error) {
        pageKept = error.code == -1 && coloured.isLockedObject(0);
      }
      check(pageKept, 'an object of a locked layer is not removed');
    } finally {
      coloured.dispose();
    }
    final sounds = RustDocument.soundNames(libraryPath: libraryPath);
    final wav = RustDocument.soundWav(0, libraryPath: libraryPath);
    check(
      sounds.length == 71 &&
          sounds.first == 'outil' &&
          sounds.last == 'sonnette' &&
          wav != null &&
          wav.length > 44 &&
          String.fromCharCodes(wav.sublist(0, 4)) == 'RIFF',
      'sounds and the bytes of a WAV file',
    );
    check(
      RustDocument.soundWav(sounds.length, libraryPath: libraryPath) == null,
      'unknown sound',
    );
    check(
      readsSvg
          ? notices.startsWith('adler2\n\n')
          : notices.startsWith('Sons enregistrés\n\n'),
      'notices of the libraries of the core, and of its recordings',
    );
    final project = document.exportProject();
    final projectSvg = document.exportSvg();
    final reopened = RustDocument.fromProject(
      project,
      libraryPath: libraryPath,
    );
    try {
      check(
        reopened.exportSvg() == projectSvg &&
            reopened.width == 1200 &&
            reopened.height == 800,
        'project preserves exact SVG and dimensions',
      );
      check(
        reopened.exportProject().join(',') == project.join(','),
        'deterministic project roundtrip',
      );
      check(
        !reopened.canRedo &&
            reopened.undo() &&
            reopened.count == 0 &&
            reopened.redo(),
        'loaded drawing supports undo and redo',
      );
      check(reopened.exportSvg() == projectSvg, 'loaded redo preserves SVG');
      project[0] ^= 1;
      check(
        reopened.exportSvg() == projectSvg,
        'loaded project owns independent points',
      );
      var corruptRejected = false;
      try {
        RustDocument.fromProject(project, libraryPath: libraryPath).dispose();
      } on FormatException {
        corruptRejected = true;
      }
      check(
        corruptRejected && document.exportSvg() == projectSvg,
        'invalid project leaves current drawing unchanged',
      );
      project[0] ^= 1;
      for (var length = 0; length < project.length; length++) {
        var truncatedRejected = false;
        try {
          RustDocument.fromProject(
            Uint8List.sublistView(project, 0, length),
            libraryPath: libraryPath,
          ).dispose();
        } on FormatException {
          truncatedRejected = true;
        }
        check(truncatedRejected, 'truncated project rejected at $length');
      }
      final withTrailing = Uint8List(project.length + 1)..setAll(0, project);
      var trailingRejected = false;
      try {
        RustDocument.fromProject(
          withTrailing,
          libraryPath: libraryPath,
        ).dispose();
      } on FormatException {
        trailingRejected = true;
      }
      check(trailingRejected, 'trailing data rejected');
      document.undo();
      final undone = RustDocument.fromProject(
        document.exportProject(),
        libraryPath: libraryPath,
      );
      try {
        check(
          undone.count == 0 && !undone.canRedo,
          'redo history intentionally excluded',
        );
      } finally {
        undone.dispose();
      }
      document.redo();
    } finally {
      reopened.dispose();
    }
    final portrait = RustDocument(
      libraryPath: libraryPath,
      width: 480,
      height: 640,
    );
    try {
      portrait.addStroke(
        const [DocumentPoint(480, 640)],
        rgb: 0xabcdef,
        width: 0.1,
      );
      final loadedPortrait = RustDocument.fromProject(
        portrait.exportProject(),
        libraryPath: libraryPath,
      );
      try {
        check(
          loadedPortrait.width == 480 &&
              loadedPortrait.height == 640 &&
              loadedPortrait.exportSvg() == portrait.exportSvg(),
          'nondefault dimensions roundtrip',
        );
      } finally {
        loadedPortrait.dispose();
      }
    } finally {
      portrait.dispose();
    }
    final shapes = RustDocument(libraryPath: libraryPath);
    try {
      shapes.addStroke(const [DocumentPoint(4, 6)], rgb: 0, width: 2);
      shapes.addShape(
        VectorKind.line,
        const DocumentPoint(10, 20),
        const DocumentPoint(50, 80),
        rgb: 0x112233,
        width: 3,
      );
      shapes.addShape(
        VectorKind.rectangle,
        const DocumentPoint(100, 120),
        const DocumentPoint(20, 30),
        rgb: 0x445566,
        width: 4,
        fillRgb: 0xaabbcc,
      );
      shapes.addShape(
        VectorKind.ellipse,
        const DocumentPoint(100, 120),
        const DocumentPoint(20, 30),
        rgb: 0x778899,
        width: 5,
        fillRgb: 0xabcdef,
      );
      final expected = shapes.exportSvg();
      check(
        shapes.strokes.map((s) => s.kind).join(',') ==
            VectorKind.values.take(4).join(','),
        'mixed vector kinds through C ABI',
      );
      check(
        shapes.strokes[2].fillRgb == 0xaabbcc &&
            shapes.strokes[1].fillRgb == null,
        'optional vector fill through C ABI',
      );
      check(
        expected.contains('<line ') &&
            expected.contains('<rect x="20" y="30" width="80" height="90"') &&
            expected.contains('<ellipse cx="60" cy="75" rx="40" ry="45"'),
        'exact SVG primitives, reversed corners',
      );
      final shapeBytes = shapes.exportProject();
      check(
        shapeBytes[8] == 6 && shapes.exportLegacyProject()?[8] == 2,
        'version 6 written; the writer of 1.0 keeps version 2',
      );
      final loadedShapes = RustDocument.fromProject(
        shapeBytes,
        libraryPath: libraryPath,
      );
      try {
        check(
          loadedShapes.exportSvg() == expected &&
              loadedShapes.strokes.last.kind == VectorKind.ellipse,
          'mixed vector project roundtrip',
        );
        check(
          loadedShapes.strokes.last.fillRgb == 0xabcdef,
          'fill preserved after reopen',
        );
        for (var i = 0; i < 4; i++) {
          check(loadedShapes.undo(), 'loaded shape undo');
        }
        for (var i = 0; i < 4; i++) {
          check(loadedShapes.redo(), 'loaded shape redo');
        }
        check(
          loadedShapes.exportSvg() == expected,
          'mixed history preserves exact SVG',
        );
      } finally {
        loadedShapes.dispose();
      }
      var degenerateRejected = false;
      try {
        shapes.addShape(
          VectorKind.ellipse,
          const DocumentPoint(10, 20),
          const DocumentPoint(10, 80),
          rgb: 0,
          width: 2,
        );
      } on RustCoreException catch (error) {
        degenerateRejected = error.code == -1;
      }
      check(
        degenerateRejected && shapes.exportSvg() == expected,
        'degenerate shape rejected without mutation',
      );
    } finally {
      shapes.dispose();
    }
    const legacyHex =
        '4544555041494e540100000040000000b0040000200300000100000002000000ccbbaa00000060400200000000004841000009420000964400004844421231d9';
    final legacy = Uint8List.fromList([
      for (var i = 0; i < legacyHex.length; i += 2)
        int.parse(legacyHex.substring(i, i + 2), radix: 16),
    ]);
    final loadedLegacy = RustDocument.fromProject(
      legacy,
      libraryPath: libraryPath,
    );
    try {
      check(
        loadedLegacy.count == 1 &&
            loadedLegacy.strokes.single.kind == VectorKind.stroke &&
            loadedLegacy.strokes.single.fillRgb == null,
        'legacy v1 imported as freehand',
      );
      check(
        loadedLegacy.exportProject()[8] == 6 &&
            loadedLegacy.exportLegacyProject()?[8] == 2 &&
            loadedLegacy.exportSvg().contains('M12.5 34.25 L1200 800 '),
        'legacy project upgraded without changing geometry',
      );
    } finally {
      loadedLegacy.dispose();
    }
    final layered = RustDocument(libraryPath: libraryPath);
    try {
      check(
        layered.layers.length == 1 &&
            layered.layers.single.visible &&
            layered.activeLayer == 0 &&
            layered.paintOrder.isEmpty,
        'one visible layer by default',
      );
      layered.addStroke(const [DocumentPoint(10, 10)], rgb: 0x111111, width: 4);
      layered.addLayer();
      layered.addText(
        const DocumentPoint(100, 200),
        const DocumentPoint(420, 296),
        text: 'Été &\n<ici>',
        rgb: 0x336699,
        size: 40,
      );
      final catalog = RustDocument.readStampCatalog(libraryPath: libraryPath);
      check(
        catalog.split('\n').where((line) => line.isNotEmpty).length >= 24 &&
            catalog.startsWith('0|etoile|'),
        'stamp catalogue text',
      );
      layered.addStamp(
        const DocumentPoint(500, 100),
        const DocumentPoint(700, 300),
        stamp: 1,
        rgb: 0xd75e56,
      );
      layered.setActiveLayer(0);
      layered.addStroke(const [DocumentPoint(20, 20)], rgb: 0x222222, width: 4);
      check(
        layered.strokes.map((s) => s.layer).join(',') == '0,1,1,0' &&
            layered.paintOrder.join(',') == '0,3,1,2' &&
            layered.layers.map((l) => l.objectCount).join(',') == '2,2',
        'objects join the active layer and paint layer by layer',
      );
      check(
        layered.strokes[1].kind == VectorKind.text &&
            layered.strokes[1].text == 'Été &\n<ici>' &&
            layered.strokes[1].width == 40 &&
            layered.strokes[2].kind == VectorKind.stamp &&
            layered.strokes[2].stamp == 1,
        'text characters and stamp identifier through C ABI',
      );
      final layeredSvg = layered.exportSvg();
      check(
        layeredSvg.contains('<g id="calque-1">') &&
            layeredSvg.contains('>Été &amp;</tspan>') &&
            layeredSvg.contains('>&lt;ici&gt;</tspan>') &&
            layeredSvg.contains('translate(500 100) scale(2 2)'),
        'layer groups, escaped text lines and scaled stamp in SVG',
      );
      final layeredBytes = layered.exportProject();
      check(
        layeredBytes[8] == 6 && layered.exportLegacyProject()?[8] == 4,
        'layers, text and stamps: version 6, project 4 for the writer of 1.0',
      );
      final reopenedLayers = RustDocument.fromProject(
        layeredBytes,
        libraryPath: libraryPath,
      );
      try {
        check(
          reopenedLayers.exportSvg() == layeredSvg &&
              reopenedLayers.exportProject().join(',') ==
                  layeredBytes.join(',') &&
              reopenedLayers.layers.length == 2 &&
              reopenedLayers.activeLayer == 0 &&
              reopenedLayers.strokes[1].text == 'Été &\n<ici>',
          'layered project roundtrip',
        );
      } finally {
        reopenedLayers.dispose();
      }
      check(
        layered.setLayerVisible(1, false) &&
            layered.paintOrder.join(',') == '0,3' &&
            !layered.exportSvg().contains('<text'),
        'a hidden layer leaves painting and export',
      );
      check(
        layered.setText(
              1,
              const DocumentPoint(100, 200),
              const DocumentPoint(300, 248),
              text: 'Autre',
              rgb: 0x336699,
              size: 40,
            ) &&
            layered.strokes[1].text == 'Autre' &&
            layered.undo() &&
            layered.strokes[1].text == 'Été &\n<ici>',
        'text replacement is one undoable command',
      );
      check(
        layered.undo() && layered.layers[1].visible && layered.redo(),
        'layer visibility is undoable',
      );
      layered.removeLayer(1);
      check(
        layered.count == 2 &&
            layered.layers.length == 1 &&
            layered.exportLegacyProject()?[8] == 2 &&
            layered.undo() &&
            layered.count == 4 &&
            layered.exportSvg().contains('<g id="calque-2">') == false,
        'removing a layer removes its objects until undo',
      );
      var invalidTextRejected = false;
      try {
        layered.addText(
          const DocumentPoint(1, 1),
          const DocumentPoint(50, 50),
          text: 'tab\tinterdit',
          rgb: 0,
          size: 20,
        );
      } on RustCoreException catch (error) {
        invalidTextRejected = error.code == -1;
      }
      check(invalidTextRejected && layered.count == 4, 'control rejected');
    } finally {
      layered.dispose();
    }
    final sheet = RustDocument(libraryPath: libraryPath);
    try {
      sheet.addShape(
        VectorKind.rectangle,
        const DocumentPoint(100, 200),
        const DocumentPoint(300, 280),
        rgb: 0x112233,
        width: 6,
      );
      check(
        sheet.paperRgb == whitePaper &&
            !sheet.setPaperColor(whitePaper) &&
            sheet.setPaperColor(0xa8d8f0) &&
            sheet.paperRgb == 0xa8d8f0 &&
            sheet.exportLegacyProject()?[8] == 4 &&
            sheet.exportSvg().contains(
              '<rect width="100%" height="100%" fill="#a8d8f0"/>',
            ),
        'sheet colour through C ABI, project 4 and SVG',
      );
      final coloured = RustDocument.fromProject(
        sheet.exportProject(),
        libraryPath: libraryPath,
      );
      try {
        check(coloured.paperRgb == 0xa8d8f0, 'sheet colour roundtrip');
      } finally {
        coloured.dispose();
      }
      check(
        sheet.undo() &&
            sheet.paperRgb == whitePaper &&
            sheet.exportLegacyProject()?[8] == 2,
        'sheet colour is one undoable command',
      );
      check(
        sheet.scaleObject(0, 1.5, width: 9) &&
            sheet.strokes.single.points.first.x == 50 &&
            sheet.strokes.single.points.first.y == 180 &&
            sheet.strokes.single.points.last.x == 350 &&
            sheet.strokes.single.points.last.y == 300 &&
            sheet.strokes.single.width == 9 &&
            !sheet.scaleObject(0, 1, width: 9) &&
            sheet.undo() &&
            sheet.strokes.single.points.first.x == 100 &&
            sheet.strokes.single.width == 6,
        'resizing around the centre is one undoable command',
      );
      var oversizedRejected = false;
      try {
        sheet.scaleObject(0, 7, width: 6);
      } on RustCoreException catch (error) {
        oversizedRejected = error.code == -1;
      }
      check(
        oversizedRejected && sheet.strokes.single.points.first.x == 100,
        'an object larger than the sheet is refused unchanged',
      );
    } finally {
      sheet.dispose();
    }
    document.dispose();
    document.dispose();
    var useAfterDisposeRejected = false;
    try {
      document.exportSvg();
    } on StateError {
      useAfterDisposeRejected = true;
    }
    check(useAfterDisposeRejected, 'disposed handle guarded');
    stdout.writeln(
      'PASS: Dart → C ABI → Rust; points, snapshots, SVG, history, native error, disposal, project roundtrip, dimensions, corruption, truncations, trailing bytes, exact shapes, optional fill, v2 roundtrip, legacy v1 import, layers, text, stamps, v4 roundtrip, sheet colour and resizing, pictures read from SVG, colouring pages on locked layers, sounds, notices of the libraries.',
    );
  } finally {
    document.dispose();
  }
}

// SPDX-License-Identifier: MIT
// The start of Color 1.5: where the studio keeps its drawings is found before
// its first image, which then shows a studio that is ready; with a drawing to
// take up again, or a folder that cannot be reached, the studio looks for
// itself as before.
import 'dart:io';

import 'package:edupaint_flutter_study/galets.dart';
import 'package:edupaint_flutter_study/gallery_storage.dart';
import 'package:edupaint_flutter_study/main.dart';
import 'package:edupaint_flutter_study/project_storage.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/studio_start.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/memory_files.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  test('a folder holds no recovery copy only when nothing is there', () async {
    final folder = await Directory.systemTemp.createTemp('color-depart-');
    addTearDown(() => folder.delete(recursive: true));
    final storage = ProjectStorage(recoveryDirectory: folder);
    expect(await storage.mayHoldRecovery(), isFalse);
    // A folder that does not exist yet, as at the very first start.
    expect(
      await ProjectStorage(
        recoveryDirectory: Directory('${folder.path}/pas/encore'),
      ).mayHoldRecovery(),
      isFalse,
    );
    final document = RustDocument();
    try {
      await storage.writeRecovery(document.exportProject());
    } finally {
      document.dispose();
    }
    expect(await storage.mayHoldRecovery(), isTrue);
    expect(await storage.readPreparedRecovery(), isNotNull);
    await storage.clearRecovery();
    expect(await storage.mayHoldRecovery(), isFalse);
  }, skip: !available);

  testWidgets('with nothing to take up again the first image shows a studio '
      'that is ready', (tester) async {
    final folder = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('color-depart-'),
    ))!;
    addTearDown(() => folder.deleteSync(recursive: true));
    final start = StudioStart(
      storage: ProjectStorage(
        recoveryDirectory: Directory('${folder.path}/reprise'),
      ),
      gallery: GalleryStorage(directory: Directory('${folder.path}/album')),
    );
    await tester.pumpWidget(EduPaintApp(files: MemoryFiles(), start: start));
    // The very first image: every button answers already.
    expect(
      tester
          .widget<GaletSaveButton>(find.byKey(const Key('saveProject')).first)
          .onPressed,
      isNotNull,
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !available);
}

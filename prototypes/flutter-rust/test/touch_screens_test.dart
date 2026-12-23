// SPDX-License-Identifier: MIT
// Color on a tablet or a telephone: the words of a finger, the studio scaled
// to the screen, two fingers that move the view, and the files of a device
// without a panel to choose a folder.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:edupaint_flutter_study/fit_to_screen.dart';
import 'package:edupaint_flutter_study/language.dart';
import 'package:edupaint_flutter_study/platform_words.dart';
import 'package:edupaint_flutter_study/studio_files.dart';
import 'package:edupaint_flutter_study/studio_painters.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/studio_driver.dart';

/// What joins the folders that Color adds to those the tablet names: the
/// separator of the machine that plays the test.
final s = Platform.pathSeparator;

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  tearDown(() => debugTouchFirstOverride = null);

  test('a panel that goes without a word does not hold the studio', () async {
    final never = Completer<String?>();
    final gone = Completer<void>();
    final pulledDown = unlessPanelGoes(never.future, () => gone.future);
    gone.complete();
    expect(await pulledDown, isNull);
    // What was chosen comes first, and stays; so does an error.
    final late = Completer<void>();
    final chosen = unlessPanelGoes(Future.value('a'), () => late.future);
    expect(await chosen, 'a');
    late.complete();
    await expectLater(
      unlessPanelGoes(
        Future<String?>.error(StateError('panneau')),
        () => Completer<void>().future,
      ),
      throwsStateError,
    );
    // A device that cannot tell when the panel goes changes nothing.
    final asked = Completer<String?>();
    final answer = unlessPanelGoes(
      asked.future,
      () => Future<void>.error(MissingPluginException()),
    );
    await Future<void>.delayed(Duration.zero);
    asked.complete('b');
    expect(await answer, 'b');
  });

  test('a finger touches where a mouse clicks, and has no Échap nor Maj', () {
    debugTouchFirstOverride = false;
    const brush =
        'Clique pour commencer ton trait, bouge, puis clique pour l’arrêter. Tu peux aussi glisser.';
    expect(forTouch(brush), brush);
    debugTouchFirstOverride = true;
    expect(
      forTouch(brush),
      'Touche pour commencer ton trait, bouge, puis touche pour l’arrêter. Tu peux aussi glisser.',
    );
    expect(
      forTouch(
        'Glisse pour créer un rectangle, ou clique sur un coin puis clique sur celui d’en face. Avec la touche Maj, il devient un carré !',
      ),
      'Glisse pour créer un rectangle, ou touche un coin puis touche celui d’en face.',
    );
    expect(
      forTouch(
        'Clique sur une couleur de ton dessin pour la reprendre. Échap garde ta couleur.',
      ),
      'Touche une couleur de ton dessin pour la reprendre.',
    );
    expect(
      forTouch('Clique dessus pour le prendre.'),
      'Touche-le pour le prendre.',
    );
    expect(
      forTouch('Clique sur une couleur : il change aussitôt.'),
      'Touche une couleur : il change aussitôt.',
    );
    expect(forTouch('Souris ou stylet.'), 'Doigt ou stylet.');
    expect(thisDevice, 'cet appareil');
    debugTouchFirstOverride = false;
    expect(thisDevice, 'cet ordinateur');
  });

  test(
    'the studio keeps its size on a large screen and shrinks on a small one',
    () {
      expect(fitScale(const Size(1180, 820)), 1);
      expect(fitScale(const Size(680, 520)), 1);
      // A short window on its side: the height decides.
      expect(fitScale(const Size(844, 390)), closeTo(390 / 520, 1e-9));
      // The studio of a telephone needs less room.
      expect(fitScale(const Size(844, 390), minimum: phoneMinimumSize), 1);
      expect(
        fitScale(const Size(480, 300), minimum: phoneMinimumSize),
        closeTo(480 / 560, 1e-9),
      );
      // A small window of an iPad: the width decides.
      expect(fitScale(const Size(340, 700)), closeTo(0.5, 1e-9));
      expect(fitScale(Size.zero), 1);
    },
  );

  group('on a tablet', () {
    setUp(() => debugTouchFirstOverride = true);

    // A telephone has a studio of its own: phone_layout_test.dart.
    testWidgets('in a small window the whole studio is there, scaled down, '
        'and a finger draws', (tester) async {
      final studio = StudioDriver(tester);
      await studio.start(size: const Size(844, 390));
      expect(tester.takeException(), isNull);
      expect(find.byType(FitToScreen), findsOneWidget);
      expect(find.byType(FittedBox), findsWidgets);
      for (final key in ['tool-stroke', 'saveProject', 'undo']) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
      await studio.drag(const Offset(-40, -20), const Offset(30, 20));
      studio.expectCount(1);
      await studio.finish();
    }, skip: !available);

    testWidgets('in a small window the images of the sheet are made for the '
        'pixels of the screen they are shown with', (tester) async {
      final studio = StudioDriver(tester);
      await studio.start(size: const Size(844, 390));
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter)
          .whereType<DocumentPainter>()
          .single;
      // The studio is laid out on 680 × 520 and shown at 390 / 520 of that:
      // drawn one pixel for one, its images are made that much smaller.
      expect(
        painter.pixelRatio,
        closeTo(tester.view.devicePixelRatio * 390 / 520, 1e-9),
      );
      await studio.finish();
    }, skip: !available);

    testWidgets('out of sight, the recovery copy is written at once, once', (
      tester,
    ) async {
      final studio = StudioDriver(tester);
      await studio.start(size: const Size(1180, 820));
      await studio.drag(const Offset(-40, -20), const Offset(30, 20));
      studio.expectCount(1);
      void go(List<AppLifecycleState> states) {
        for (final state in states) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      }

      final before = studio.recovery.writes;
      // As a tablet leaves Color: hidden, then paused. The studio hears
      // both, and writes one copy, without waiting for its pause.
      go(const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      await tester.pump();
      expect(studio.recovery.writes, before + 1);
      await tester.pump(const Duration(seconds: 6));
      expect(studio.recovery.writes, before + 1);
      // Back, and away again with nothing new: nothing more to write.
      go(const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pump();
      go(const [AppLifecycleState.inactive, AppLifecycleState.hidden]);
      await tester.pump(const Duration(seconds: 6));
      expect(studio.recovery.writes, before + 1);
      go(const [AppLifecycleState.inactive, AppLifecycleState.resumed]);
      await tester.pump();
      await studio.finish();
    }, skip: !available);

    testWidgets('two fingers move the view and draw nothing', (tester) async {
      final studio = StudioDriver(tester);
      await studio.start(size: const Size(1180, 820));
      final center = studio.sheetCenter;
      final first = await tester.startGesture(
        center - const Offset(60, 0),
        kind: PointerDeviceKind.touch,
        pointer: 1,
      );
      await first.moveBy(const Offset(4, 0));
      await tester.pump();
      final second = await tester.startGesture(
        center + const Offset(60, 0),
        kind: PointerDeviceKind.touch,
        pointer: 2,
      );
      await tester.pump();
      for (var step = 0; step < 5; step++) {
        await first.moveBy(const Offset(-12, 3));
        await second.moveBy(const Offset(12, 3));
        await tester.pump();
      }
      await first.up();
      await second.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The trait the first finger began was let go.
      studio.expectCount(0);
      // The sheet is drawn larger than before: the fit button can bring it
      // back, which it only offers when the view moved.
      await studio.drag(const Offset(-20, -10), const Offset(20, 10));
      studio.expectCount(1);
      await studio.finish();
    }, skip: !available);
  });

  group('the files of a tablet', () {
    late Directory folder;
    setUp(() async {
      folder = await Directory.systemTemp.createTemp('color-mobile-files-');
    });
    tearDown(() async {
      await folder.delete(recursive: true);
    });

    StudioFiles files({StudioHandOver? handOver}) => StudioFiles(
      mobile: true,
      documentsDirectory: () async => '${folder.path}/documents',
      outboxDirectory: () async => '${folder.path}/temporary',
      handOver: handOver,
    );

    test('a drawing is saved in Color’s folder, under a free name', () async {
      final studio = files();
      final first = await studio.chooseSave();
      expect(
        first,
        '${folder.path}/documents${s}Dessins${s}Mon dessin.edupaint',
      );
      await File(first!).writeAsBytes([1, 2, 3]);
      // Saved again, it stays where it is.
      expect(await studio.chooseSave(currentPath: first), first);
      // A new drawing takes the next free name.
      expect(
        await studio.chooseSave(),
        '${folder.path}/documents${s}Dessins${s}Mon dessin 2.edupaint',
      );
      // A drawing opened from elsewhere is saved in Color's folder, under
      // its own name.
      expect(
        await studio.chooseSave(currentPath: '/ailleurs/La mer.edupaint'),
        '${folder.path}/documents${s}Dessins${s}La mer.edupaint',
      );
      expect(studio.shownPath(first), 'Mon dessin.edupaint');
    });

    test('the folder is the same in every language', () async {
      final studio = files();
      final french = await studio.chooseSave();
      await File(french!).writeAsBytes([1, 2, 3]);
      appLanguage.value = AppLanguage.english;
      try {
        // Saved again in English, the drawing stays where it is; a new one
        // goes beside it, under its English name.
        expect(await studio.chooseSave(currentPath: french), french);
        expect(
          await studio.chooseSave(),
          '${folder.path}/documents${s}Dessins${s}My drawing.edupaint',
        );
      } finally {
        appLanguage.value = AppLanguage.french;
      }
    });

    test('an image is handed to the system’s panel, then taken out', () async {
      final handed = <(String, String, String, List<int>)>[];
      final studio = files(
        handOver: (path, name, mime) async {
          handed.add((path, name, mime, await File(path).readAsBytes()));
          return 'Dessin pour mamie.png';
        },
      );
      final path = await studio.choosePng(currentPath: '/x/La mer.edupaint');
      expect(path, '${folder.path}/temporary${s}color-outbox${s}La mer.png');
      await studio.writePng(path!, Uint8List.fromList([9, 8, 7]));
      expect(handed.single.$2, 'La mer.png');
      expect(handed.single.$3, 'image/png');
      expect(handed.single.$4, [9, 8, 7]);
      expect(File(path).existsSync(), isFalse);
      expect(studio.shownPath(path), 'Dessin pour mamie.png');

      final svg = await studio.chooseExport();
      expect(svg, '${folder.path}/temporary${s}color-outbox${s}Mon dessin.svg');
      await studio.writeSvgBytes(svg!, Uint8List.fromList([60, 115]));
      expect(handed.last.$3, 'image/svg+xml');
    });

    test('a closed panel writes nothing and says nothing wrong', () async {
      final studio = files(handOver: (path, name, mime) async => null);
      final path = await studio.choosePng();
      await expectLater(
        studio.writePng(path!, Uint8List.fromList([1])),
        throwsA(isA<CopyNotHandedOver>()),
      );
      expect(File(path).existsSync(), isFalse);
    });
  });
}

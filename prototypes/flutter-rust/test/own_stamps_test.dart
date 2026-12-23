// SPDX-License-Identifier: MIT
// « Mes tampons » (Color 1.5): a drawing made into a stamp, posed, saved
// with its sheet, kept from one session to the next, then taken off the list.
import 'dart:convert';
import 'dart:io';

import 'package:edupaint_flutter_study/drawing_to_stamp.dart';
import 'package:edupaint_flutter_study/own_stamps.dart';
import 'package:edupaint_flutter_study/png_export.dart';
import 'package:edupaint_flutter_study/rust_document.dart';
import 'package:edupaint_flutter_study/stamp_catalog.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/studio_driver.dart';

const _square = '#ff0000,#ff0000,0.5,M 10 10 L 90 10 L 90 90 L 10 90 Z';
const _dot = '#0000ff,-,0,M 40 40 L 60 40 L 50 60 Z';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  final shots = Platform.environment['COLOR_SHOTS'];

  group('the list', () {
    late Directory folder;
    late File file;
    setUp(() {
      folder = Directory.systemTemp.createTempSync('color-tampons');
      file = File('${folder.path}/Color/tampons.json');
    });
    tearDown(() => folder.deleteSync(recursive: true));

    test('keeps its stamps, the latest first, under names of their own, '
        'from one session to the next', () async {
      final own = await OwnStamps.openFile(file);
      expect(own.stamps, isEmpty);
      final first = own.add(_square);
      final second = own.add(_dot);
      expect(own.add(_square), same(first));
      expect([for (final s in own.stamps) s.name], [2, 1]);
      expect(second.number, isNot(first.number));
      expect(await own.written, isTrue);
      own.remove(first);
      // The name that is free again is the next one's.
      expect(own.add('$_square;$_dot').name, 1);
      expect(await own.written, isTrue);
      final again = await OwnStamps.openFile(file);
      expect([for (final s in again.stamps) s.name], [1, 2]);
      expect(again.stamps.last.drawing, _dot);
      expect(again.numbered(second.number)!.label, 'Tampon 2');
      expect(folder.listSync(recursive: true).whereType<File>(), hasLength(1));
    });

    test('a file that is not one, or holds something else, gives no stamp '
        'that cannot be painted', () async {
      file.createSync(recursive: true);
      for (final text in [
        'pas du JSON',
        '[]',
        '{"tampons": 3}',
        jsonEncode({
          'tampons': [
            {'nom': 0, 'dessin': _dot},
            {'nom': 1, 'dessin': '<svg/>'},
            {'nom': 2, 'dessin': '#ff0000,-,0,'},
            {'nom': 'x', 'dessin': _dot},
          ],
        }),
      ]) {
        file.writeAsStringSync(text);
        expect((await OwnStamps.openFile(file)).stamps, isEmpty, reason: text);
        // What a child made is not thrown away with the next stamp.
        expect(File('${file.path}.abime').readAsStringSync(), text);
      }
    });

    test(
      'a list with a stamp of a later Color is kept beside the new one',
      () async {
        final before = jsonEncode({
          'tampons': [
            {'nom': 1, 'dessin': _dot},
            {'nom': 2, 'dessin': 'v2:$_square'},
          ],
        });
        file
          ..createSync(recursive: true)
          ..writeAsStringSync(before);
        final own = await OwnStamps.openFile(file);
        expect(own.stamps.single.drawing, _dot);
        own.add(_square);
        expect(await own.written, isTrue);
        expect(File('${file.path}.abime').readAsStringSync(), before);
        expect((await OwnStamps.openFile(file)).stamps, hasLength(2));
      },
    );

    test('says when it could not be written', () async {
      File('${folder.path}/Color').writeAsStringSync('un fichier');
      final own = await OwnStamps.openFile(file);
      own.add(_dot);
      expect(await own.written, isFalse);
      expect(own.stamps, hasLength(1));
    });

    test('never holds more than forty', () {
      final own = OwnStamps.memory();
      for (var i = 0; i < 45; i++) {
        own.add(
          '$_dot;#0000${(i + 16).toRadixString(16)},-,0,M 0 0 L 9 9 L 0 9 Z',
        );
      }
      expect(own.stamps, hasLength(OwnStamps.capacity));
      expect(own.full, isTrue);
    });
  });

  test('a stamp of one’s own is painted and touched like another', () {
    final id = ownStampNumber(_square);
    expect(id, greaterThanOrEqualTo(firstOwnStamp));
    final art = StampCatalog.instance[id]!;
    expect(art.isOwn, isTrue);
    expect(art.takesColour, isFalse);
    expect(StampTheme.holding(art), StampTheme.mine);
    const bounds = Rect.fromLTWH(0, 0, 100, 100);
    expect(art.inkAt(const Offset(50, 50), bounds, 0x00ff00), 0xff0000);
    expect(art.inkAt(const Offset(2, 2), bounds, 0x00ff00), isNull);
    // A path that cannot be read is no stamp.
    final wrong = ownStampNumber('#ff0000,-,0,M 10 Z');
    expect(StampCatalog.instance[wrong], isNull);
    expect(StampCatalog.instance[firstOwnStamp + 100000], isNull);
  }, skip: !available);

  testWidgets('what is drawn becomes a stamp, which goes with its sheet', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final document = RustDocument(width: 1200, height: 800);
      expect(await stampDrawingOf(document), isNull);
      document.addObject(
        VectorKind.ellipse,
        const [DocumentPoint(300, 200), DocumentPoint(700, 600)],
        rgb: 0x29323a,
        width: 10,
        fillRgb: 0xffd23f,
      );
      for (final x in [430.0, 570.0]) {
        document.addObject(
          VectorKind.ellipse,
          [DocumentPoint(x - 25, 320), DocumentPoint(x + 25, 380)],
          rgb: 0x29323a,
          width: 2,
          fillRgb: 0x29323a,
        );
      }
      document.addObject(
        VectorKind.stroke,
        const [
          DocumentPoint(400, 460),
          DocumentPoint(450, 510),
          DocumentPoint(550, 510),
          DocumentPoint(600, 460),
        ],
        rgb: 0xc0392b,
        width: 14,
      );
      final drawing = (await stampDrawingOf(document))!;
      expect(drawing.length, lessThan(maxStampDrawing));
      final id = ownStampNumber(drawing);
      final art = StampCatalog.instance[id]!;
      const box = Rect.fromLTWH(0, 0, 100, 100);
      bool near(int? a, int b) =>
          a != null &&
          [16, 8, 0].every(
            (shift) => (((a >> shift) & 255) - ((b >> shift) & 255)).abs() < 12,
          );
      expect(near(art.inkAt(const Offset(50, 45), box, 0), 0xffd23f), isTrue);
      expect(near(art.inkAt(const Offset(33, 38), box, 0), 0x29323a), isTrue);
      expect(art.inkAt(const Offset(4, 4), box, 0), isNull);

      final sheet = RustDocument(width: 1200, height: 800)
        ..addStamp(
          const DocumentPoint(100, 100),
          const DocumentPoint(500, 500),
          stamp: id,
          rgb: 0,
        );
      sheet.addObject(
        VectorKind.stamp,
        const [DocumentPoint(600, 200), DocumentPoint(900, 500)],
        rgb: 0,
        width: 1,
        param: id,
        look: const ObjectLook(rotation: 1, mirrorX: true),
      );
      expect([for (final s in sheet.strokes) s.stamp], [id, id]);
      expect(sheet.strokes.first.text, isNull);
      sheet.undo();
      sheet.redo();
      expect(sheet.strokes, hasLength(2));
      final again = RustDocument.fromProject(sheet.exportProject());
      expect([for (final s in again.strokes) s.stamp], [id, id]);
      expect(again.exportSvg(), sheet.exportSvg());
      if (shots != null) {
        for (final (name, shown) in [('dessin', document), ('tampon', again)]) {
          File('$shots/$name.png').writeAsBytesSync(
            await exportDocumentPng(
              shown.visibleStrokes,
              width: 1200,
              height: 800,
              paperRgb: shown.paperRgb,
            ),
          );
        }
      }
      again.dispose();
      sheet.dispose();
      document.dispose();
    });
  }, skip: !available);

  testWidgets(
    'a child makes a stamp of its drawing, poses it, then takes it away',
    (tester) async {
      final own = OwnStamps.memory();
      final studio = StudioDriver(tester, ownStamps: own);
      await studio.start();
      Future<void> make(String answer) async {
        await studio.tap('makeStamp');
        final said = find.textContaining(answer);
        for (var i = 0; i < 300 && said.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      await studio.tap('tool-stamp');
      await studio.tap('chooseStamp');
      await studio.tap('stampTheme-mine');
      expect(find.byKey(const Key('removeStamp')), findsNothing);
      // Nothing is drawn yet.
      await make('Dessine d’abord');
      expect(find.textContaining('Dessine d’abord'), findsOneWidget);
      expect(own.stamps, isEmpty);

      await studio.tap('tool-stroke');
      await studio.drag(const Offset(-200, -80), const Offset(-60, 40));
      studio.expectCount(1);
      await studio.tap('tool-stamp');
      await studio.tap('chooseStamp');
      await studio.tap('stampTheme-mine');
      await make('est devenu un tampon');
      expect(own.stamps, hasLength(1));
      expect(find.textContaining('est devenu un tampon'), findsOneWidget);
      studio.expectCount(1);
      await studio.drag(const Offset(40, -80), const Offset(180, 60));
      studio.expectCount(2);

      await studio.tap('chooseStamp');
      expect(
        find.byKey(
          Key('stamp-${StampCatalog.instance[own.stamps.single.number]!.key}'),
        ),
        findsOneWidget,
      );
      await studio.tap('removeStamp');
      await studio.tap('confirmStampRemoval');
      expect(own.stamps, isEmpty);
      // The one that was posed stays on the sheet.
      studio.expectCount(2);
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );
}

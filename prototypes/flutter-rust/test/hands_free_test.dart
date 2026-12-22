// SPDX-License-Identifier: MIT
// « Pour toutes les mains » (Color 1.5): a mouse that never presses, one
// switch, two switches. Real Rust documents and the whole studio; only the
// native panels, the disk and the recovery are in memory.
import 'dart:io';

import 'package:edupaint_flutter_study/galets.dart';
import 'package:edupaint_flutter_study/hands_free.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/studio_driver.dart';

HandTarget _target(String label, double left, double top, [double side = 48]) =>
    HandTarget(
      0,
      SemanticsAction.tap,
      Rect.fromLTWH(left, top, side, side),
      label,
    );

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  Finder key(String name) => find.byKey(Key(name));

  Future<StudioDriver> open(
    WidgetTester tester,
    StudioOptions options, {
    Size size = const Size(1280, 800),
  }) async {
    final store = StudioOptionsStore.memory(options);
    addTearDown(store.dispose);
    final studio = StudioDriver(tester, options: store);
    await studio.start(size: size);
    await tester.pump(const Duration(milliseconds: 500));
    return studio;
  }

  bool toolIs(WidgetTester tester, String name) => tester
      .widget<GaletButton>(
        find.ancestor(
          of: find.byKey(Key('tool-$name')),
          matching: find.byType(GaletButton),
          matchRoot: true,
        ),
      )
      .selected;

  HandsPicture shown(WidgetTester tester) =>
      tester.state<HandsFreeState>(find.byType(HandsFree)).picture.value;

  group('groups', () {
    test('what stands close is one group, and a long line is shared', () {
      final groups = handGroups([
        for (var i = 0; i < 9; i++) _target('outil $i', 100 + i * 52.0, 700),
        for (var i = 0; i < 2; i++) _target('haut $i', 10 + i * 52.0, 20),
      ]);
      expect(
        [
          for (final group in groups) [for (final t in group) t.label],
        ],
        [
          ['haut 0', 'haut 1'],
          ['outil 0', 'outil 1', 'outil 2', 'outil 3', 'outil 4'],
          ['outil 5', 'outil 6', 'outil 7', 'outil 8'],
        ],
      );
    });

    test('a rail stays together, and a panel goes line by line', () {
      final rail = handGroups([
        for (var i = 0; i < 5; i++) _target('rail $i', 4, 10 + i * 54.0),
      ]);
      expect(rail.single.map((t) => t.label).first, 'rail 0');
      final panel = handGroups([
        for (var line = 0; line < 2; line++)
          for (var i = 0; i < 4; i++)
            _target('$line-$i', 200 + i * 60.0, 200 + line * 60.0),
      ]);
      expect(panel.length, 2);
      expect(panel.last.map((t) => t.label), ['1-0', '1-1', '1-2', '1-3']);
    });
  });

  group('a pointer at rest', () {
    Future<TestGesture> mouseAt(WidgetTester tester, Offset place) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(640, 2));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(place);
      return mouse;
    }

    // Frames for [milliseconds], as a screen shows them.
    Future<void> rest(WidgetTester tester, int milliseconds) async {
      for (var time = 0; time < milliseconds; time += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('chooses a tool, once, and only once it has rested', (
      tester,
    ) async {
      await open(
        tester,
        const StudioOptions(dwell: DwellTime.medium),
      );
      final mouse = await mouseAt(tester, tester.getCenter(key('tool-eraser')));
      await rest(tester, 700);
      expect(shown(tester).restsAt, isNotNull, reason: 'the ring is seen');
      expect(shown(tester).rested, inInclusiveRange(.4, .8));
      expect(toolIs(tester, 'eraser'), isFalse);
      await rest(tester, 700);
      expect(toolIs(tester, 'eraser'), isTrue);
      expect(shown(tester).restsAt, isNull);
      // It stays there: nothing more happens.
      await rest(tester, 3000);
      expect(shown(tester).restsAt, isNull);
      await mouse.moveTo(tester.getCenter(key('tool-stroke')));
      await rest(tester, 1400);
      expect(toolIs(tester, 'stroke'), isTrue);
    }, skip: !available);

    testWidgets('draws a trait: a rest begins it, another ends it', (
      tester,
    ) async {
      final studio = await open(
        tester,
        const StudioOptions(dwell: DwellTime.short),
      );
      final from = studio.sheetCenter - const Offset(120, 0);
      final mouse = await mouseAt(tester, from);
      await rest(tester, 900);
      studio.expectCount(0);
      for (var step = 1; step <= 12; step++) {
        await mouse.moveTo(from + Offset(step * 20.0, step.isEven ? 6 : 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await rest(tester, 900);
      await tester.pump(const Duration(milliseconds: 400));
      studio.expectCount(1);
      // Away from the end of the trait, no trait goes on.
      await mouse.moveTo(from + const Offset(0, 90));
      await tester.pump(const Duration(milliseconds: 16));
      studio.expectCount(1);
    }, skip: !available);

    testWidgets('a hand that trembles rests all the same', (tester) async {
      await open(tester, const StudioOptions(dwell: DwellTime.short));
      final place = tester.getCenter(key('tool-fill'));
      final mouse = await mouseAt(tester, place);
      for (var time = 0; time < 900; time += 50) {
        await mouse.moveTo(place + Offset(time % 100 == 0 ? 7 : -7, 5));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(toolIs(tester, 'fill'), isTrue);
    }, skip: !available);

    testWidgets('beside the buttons and the sheet, nothing happens', (
      tester,
    ) async {
      final studio = await open(
        tester,
        const StudioOptions(dwell: DwellTime.short),
      );
      await mouseAt(tester, const Offset(640, 60));
      await rest(tester, 2500);
      expect(shown(tester).restsAt, isNull);
      studio.expectCount(0);
    }, skip: !available);

    testWidgets('a dialog is not closed by a pointer beside it', (
      tester,
    ) async {
      final studio = await open(
        tester,
        const StudioOptions(dwell: DwellTime.short),
      );
      await studio.openOptions();
      expect(find.byType(Dialog), findsWidgets);
      await mouseAt(tester, const Offset(20, 400));
      await rest(tester, 2500);
      expect(find.byType(Dialog), findsWidgets);
    }, skip: !available);

    testWidgets('a pointer that presses does what it always did', (
      tester,
    ) async {
      await open(
        tester,
        const StudioOptions(dwell: DwellTime.long),
      );
      final mouse = await mouseAt(tester, tester.getCenter(key('tool-stamp')));
      await mouse.down(tester.getCenter(key('tool-stamp')));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(toolIs(tester, 'stamp'), isTrue);
      await rest(tester, 3000);
      expect(shown(tester).restsAt, isNull, reason: 'it has just pressed');
    }, skip: !available);
  });

  group('switches', () {
    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }

    Future<void> next(WidgetTester tester) =>
        press(tester, LogicalKeyboardKey.space);
    Future<void> choose(WidgetTester tester) =>
        press(tester, LogicalKeyboardKey.enter);

    // With two switches, the light goes to what is called [name], through
    // its group.
    Future<void> goTo(WidgetTester tester, String name) async {
      for (var group = 0; group < 30; group++) {
        final before = shown(tester);
        if (before.name == name) return;
        if (before.name.isEmpty) {
          await choose(tester);
          for (var item = 0; item < 8 && shown(tester).inGroup; item++) {
            if (shown(tester).name == name) return;
            await next(tester);
          }
          // Out of the group again: on the one that was just looked in.
        }
        await next(tester);
      }
      fail('« $name » was never lit');
    }

    testWidgets('two switches choose a tool', (tester) async {
      await open(tester, const StudioOptions(switches: SwitchMode.two));
      expect(shown(tester).name, 'La feuille');
      await goTo(tester, 'Gomme');
      expect(toolIs(tester, 'eraser'), isFalse);
      await choose(tester);
      expect(toolIs(tester, 'eraser'), isTrue);
      expect(shown(tester).name, 'La feuille', reason: 'then back to draw');
    }, skip: !available);

    testWidgets('two switches draw a trait with the rose of the winds', (
      tester,
    ) async {
      final studio = await open(
        tester,
        const StudioOptions(switches: SwitchMode.two),
      );
      await choose(tester);
      expect(shown(tester).rose, RoseStep.press);
      expect(
        (shown(tester).roseAt! - studio.sheetCenter).distance,
        lessThan(2),
      );
      await choose(tester);
      expect(shown(tester).toolDown, isTrue);
      expect(shown(tester).rose, RoseStep.north);
      await next(tester);
      await next(tester);
      expect(shown(tester).rose, RoseStep.east);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(shown(tester).leading, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(shown(tester).leading, isFalse, reason: 'either switch stops it');
      expect(shown(tester).roseAt!.dx, greaterThan(studio.sheetCenter.dx + 80));
      expect(shown(tester).roseAt!.dy, closeTo(studio.sheetCenter.dy, 1));
      studio.expectCount(0);
      for (var step = 0; step < 6; step++) {
        await next(tester);
      }
      expect(shown(tester).rose, RoseStep.leave);
      await choose(tester);
      studio.expectCount(1);
      expect(shown(tester).rose, isNull, reason: 'the buttons again');
    }, skip: !available);

    testWidgets('a stamp is posed by one press', (tester) async {
      final studio = await open(
        tester,
        const StudioOptions(switches: SwitchMode.two),
      );
      await goTo(tester, 'Tampon');
      await choose(tester);
      expect(toolIs(tester, 'stamp'), isTrue);
      while (shown(tester).name != 'La feuille') {
        await next(tester);
      }
      await choose(tester);
      await choose(tester);
      studio.expectCount(1);
      expect(shown(tester).toolDown, isFalse);
    }, skip: !available);

    testWidgets('with one switch the light goes by itself', (tester) async {
      await open(tester, const StudioOptions(switches: SwitchMode.one));
      expect(shown(tester).name, 'La feuille');
      final seen = <String>{};
      final first = shown(tester).lit;
      await tester.pump(const Duration(milliseconds: 1600));
      expect(shown(tester).lit, isNot(first));
      for (var step = 0; step < 200 && !seen.contains('Gomme'); step++) {
        if (!shown(tester).inGroup && shown(tester).name.isEmpty) {
          await press(tester, LogicalKeyboardKey.space);
        }
        if (shown(tester).inGroup) {
          for (var item = 0; item < 14 && shown(tester).inGroup; item++) {
            seen.add(shown(tester).name);
            if (seen.contains('Gomme')) break;
            await tester.pump(const Duration(milliseconds: 1550));
          }
        }
        if (!seen.contains('Gomme')) {
          await tester.pump(const Duration(milliseconds: 1550));
        }
      }
      expect(shown(tester).name, 'Gomme');
      await press(tester, LogicalKeyboardKey.enter);
      expect(toolIs(tester, 'eraser'), isTrue);
    }, skip: !available);

    testWidgets('what a press opens is lit first, and « Mon dessin » closes', (
      tester,
    ) async {
      await open(tester, const StudioOptions(switches: SwitchMode.two));
      for (var step = 0; step < 40; step++) {
        final now = shown(tester);
        if (now.inGroup && now.name.startsWith('Mon dessin')) break;
        if (!now.inGroup && now.name.isEmpty) {
          await choose(tester);
          if (shown(tester).name.startsWith('Mon dessin')) break;
          while (shown(tester).inGroup) {
            await next(tester);
          }
        }
        await next(tester);
      }
      expect(shown(tester).name, startsWith('Mon dessin'));
      await choose(tester);
      expect(key('galetPanel-drawing'), findsOneWidget);
      await choose(tester);
      expect(shown(tester).inGroup, isTrue);
      expect(shown(tester).name, 'Nouveau');
    }, skip: !available);

    testWidgets(
      'without the option, Espace and Entrée are what they were',
      (tester) async {
        final studio = await open(tester, const StudioOptions());
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump(const Duration(seconds: 5));
        expect(shown(tester).lit, isNull);
        expect(tester.binding.semanticsEnabled, isFalse);
        studio.expectCount(0);
      },
      skip: !available,
      semanticsEnabled: false,
    );
  });
}

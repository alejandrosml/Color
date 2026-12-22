// SPDX-License-Identifier: MIT
// Real Rust documents; only dialogs' destinations and storage are in memory.
import 'dart:io';

import 'package:edupaint_flutter_study/help_dialog.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:edupaint_flutter_study/studio_tool.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_printer.dart';
import 'support/studio_driver.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  // The rectangle, the oval and the magnet answer among the choices of
  // « Formes », when they are shown.
  StudioTool selectedTool(WidgetTester tester) {
    for (final tool in StudioTool.values) {
      final button = find.byKey(Key(tool.keyName));
      if (button.evaluate().isEmpty) continue;
      final selected = tester
          .getSemantics(button)
          .flagsCollection
          .isSelected
          .toBoolOrNull();
      if (selected ?? false) return tool;
    }
    fail('No tool is announced as selected.');
  }

  testWidgets('every tool has a key, a name and a sentence of its own', (
    tester,
  ) async {
    // The nine of Color 1.0, then Magie, Formes and Aimant.
    expect(StudioTool.values, hasLength(12));
    expect(
      StudioTool.values.map((tool) => tool.keyName).toSet(),
      hasLength(12),
    );
    expect(StudioTool.values.map((tool) => tool.label).toSet(), hasLength(12));
    expect(StudioTool.values.map((tool) => tool.help).toSet(), hasLength(12));
    for (final tool in StudioTool.values) {
      expect(tool.help.length, greaterThan(30), reason: tool.name);
      expect(tool.help, endsWith(tool.help.endsWith('!') ? '!' : '.'));
    }
    // Buttons created before the tools had a type keep their keys.
    expect(StudioTool.brush.keyName, 'tool-stroke');
    expect(StudioTool.select.keyName, 'tool-select');
    expect(StudioTool.eraser.keyName, 'tool-eraser');
    expect(StudioTool.fill.keyName, 'tool-fill');
    expect(StudioTool.magic.keyName, 'tool-magic');
    expect(StudioTool.shapes.keyName, 'tool-shapes');
    expect(StudioTool.magnet.keyName, 'tool-magnet');
    expect(StudioTool.values.indexOf(StudioTool.select), 8);
  });

  testWidgets(
    'Comment faire ? explains every tool, closes by Entrée or Échap and changes nothing',
    (tester) async {
      final printer = FakePrinter();
      final studio = StudioDriver(tester, printer: printer.call);
      await studio.start();
      await studio.tap('tool-stamp');
      await studio.click();
      await studio.tap('saveProject');
      final before = await studio.svg();

      await studio.tap('showHelp');
      expect(find.byKey(const Key('helpDialog')), findsOneWidget);
      expect(find.text('Comment faire ?'), findsOneWidget);
      for (final tool in StudioTool.values) {
        final row = find.byKey(Key('help-${tool.name}'), skipOffstage: false);
        expect(row, findsOneWidget, reason: tool.name);
        expect(
          find.descendant(
            of: row,
            matching: find.text(tool.help, skipOffstage: false),
          ),
          findsOneWidget,
          reason: tool.name,
        );
      }
      for (final key in [
        'help-colours',
        'help-size-kind',
        'help-point',
        'help-my-drawing',
        'help-universes',
        'help-decor',
        'help-watch',
        'help-layers',
        'help-big-sheet',
        'help-print',
      ]) {
        expect(find.byKey(Key(key), skipOffstage: false), findsOneWidget);
      }
      // Every colour is a setting for grown-ups: its help waits for it.
      expect(
        find.byKey(const Key('help-picker'), skipOffstage: false),
        findsNothing,
      );
      // Printing is explained with its picture, and with its keys.
      expect(
        find.descendant(
          of: find.byKey(const Key('help-print'), skipOffstage: false),
          matching: find.textContaining(
            'Rien ne s’imprime avant que tu le confirmes',
            skipOffstage: false,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text('${HelpDialog.commandKey} + P', skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.text('Imprimer ton dessin.', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text('Avec le clavier', skipOffstage: false), findsOneWidget);
      // While it is open, menu commands neither stack a dialog nor write.
      final menu = studio.menu;
      menu.onNew!();
      menu.onOpen!();
      menu.onSave!();
      menu.onAbout!();
      menu.onLayers!();
      menu.onHelp!();
      menu.onPrint!();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog, skipOffstage: false), findsOneWidget);
      expect(studio.files.saveDialogCount, 1);
      expect(printer.requests, isEmpty);

      // The way back is focused: Entrée closes the help.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('helpDialog')), findsNothing);

      // F1 opens it from the keyboard, Échap closes it.
      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('helpDialog')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('helpDialog')), findsNothing);

      // The menu of the Mac opens the same help.
      studio.menu.onHelp!();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('helpDialog')), findsOneWidget);
      await studio.tap('closeHelp');

      studio.expectCount(1);
      expect(studio.isDirty, isFalse);
      expect(await studio.svg(), before);
      // The tool chosen before is still the tool.
      expect(selectedTool(tester), StudioTool.stamp);
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets('the help follows what the grown-up chose', (tester) async {
    Future<void> show(StudioOptions options) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HelpDialog(options: options)),
      ),
    );
    bool shown(String key) =>
        find.byKey(Key(key), skipOffstage: false).evaluate().isNotEmpty;

    await show(StudioOptions.defaults);
    expect(shown('help-picker'), isFalse);
    expect(shown('help-decor'), isTrue);
    expect(find.text('F2, Maj + F2', skipOffstage: false), findsOneWidget);

    await show(StudioOptions.defaults.copyWith(grownUpColours: true));
    expect(shown('help-picker'), isTrue);
    expect(
      find.text('Toutes les couleurs, pour les grands', skipOffstage: false),
      findsOneWidget,
    );

    await show(
      StudioOptions.defaults.copyWith(
        decorNames: false,
        decorWatch: false,
        universeFixed: true,
      ),
    );
    expect(shown('help-decor'), isFalse);
    expect(shown('help-watch'), isFalse);
    expect(shown('help-universes'), isFalse);
    expect(find.text('F2, Maj + F2', skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the keys named in the help are those of this computer', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HelpDialog())),
    );
    final command = defaultTargetPlatform == TargetPlatform.macOS
        ? '⌘'
        : 'Ctrl';
    expect(HelpDialog.commandKey, command);
    expect(find.text('$command + Z', skipOffstage: false), findsOneWidget);
    expect(
      find.text('Maj + $command + Z', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('1 à 9', skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets(
    'the help scrolls in a small window with enlarged text and stays closable',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start(size: const Size(680, 480), textScale: 2);
      // In a small window the help waits in « Mon dessin ».
      await pressAction(tester, 'showHelp');
      expect(find.byKey(const Key('helpDialog')), findsOneWidget);
      expect(tester.takeException(), isNull);
      // The last line is reached by scrolling, the way back stays in view.
      final last = find.text(
        'Arrêter le geste en cours, sans rien changer.',
        skipOffstage: false,
      );
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      expect(tester.getRect(last).bottom, lessThanOrEqualTo(480));
      final close = tester.getRect(find.byKey(const Key('closeHelp')));
      expect(close.bottom, lessThanOrEqualTo(480));
      expect(close.height, greaterThanOrEqualTo(48));
      await studio.tap('closeHelp');
      expect(find.byKey(const Key('helpDialog')), findsNothing);
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets(
    'the number keys choose the tools in their order, alone and on the page only',
    (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      expect(selectedTool(tester), StudioTool.brush);
      const digits = [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
        LogicalKeyboardKey.digit5,
        LogicalKeyboardKey.digit6,
        LogicalKeyboardKey.digit7,
        LogicalKeyboardKey.digit8,
        LogicalKeyboardKey.digit9,
      ];
      // The buttons of the bar, « Formes » with its rectangle first.
      for (var number = 8; number >= 0; number--) {
        await tester.sendKeyEvent(digits[number]);
        await tester.pumpAndSettle();
        expect(selectedTool(tester).group, ToolGroup.values[number]);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.pumpAndSettle();
      await studio.reveal('tool-rectangle');
      expect(selectedTool(tester), StudioTool.rectangle);
      await studio.closePanel();
      // The numeric keypad too.
      await tester.sendKeyEvent(LogicalKeyboardKey.numpad7);
      await tester.pumpAndSettle();
      expect(selectedTool(tester), StudioTool.eraser);
      // Zero and a number held with Ctrl are not tool keys.
      await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(selectedTool(tester), StudioTool.eraser);

      // A digit typed into a text is a character, not a command.
      await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
      await tester.pumpAndSettle();
      expect(selectedTool(tester), StudioTool.text);
      await studio.click();
      expect(find.byKey(const Key('textDialog')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pumpAndSettle();
      await studio.write('1 2 3');
      await studio.tap('confirmText');
      expect(selectedTool(tester), StudioTool.text);
      studio.expectCount(1);

      // While a gesture is in progress the tool does not change under it.
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        studio.sheetCenter + studio.at(200, 600),
      );
      await gesture.moveTo(studio.sheetCenter + studio.at(300, 650));
      await tester.sendKeyEvent(LogicalKeyboardKey.digit9);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selectedTool(tester), StudioTool.brush);
      studio.expectCount(2);
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );
}

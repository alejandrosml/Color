// SPDX-License-Identifier: MIT
// A walk through Color in each of its languages (Color 1.5): everything it
// opens fits its window, whatever the length of the words, and no sentence
// is left in French.
import 'dart:io';

import 'package:edupaint_flutter_study/galets.dart';
import 'package:edupaint_flutter_study/language.dart';
import 'package:edupaint_flutter_study/platform_words.dart';
import 'package:edupaint_flutter_study/options_dialog.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/memory_gallery.dart';
import 'support/review_fonts.dart';
import 'support/studio_driver.dart';

/// The French sentences that [language] says otherwise, as what a text on
/// the screen may be: their values are anything.
List<RegExp> _frenchNotSaid(AppLanguage language) => [
  for (final MapEntry(key: french, value: said) in language.pack.words.entries)
    // « Color », « {0}.zip », « {0} {1}, {2}. »: what is the same, or too
    // short to be told from a value.
    if (said != french &&
        french
                .replaceAll(RegExp(r'\{\d\}|[^\p{L}]', unicode: true), '')
                .length >
            3)
      RegExp(
        '^${french.split(RegExp(r'\{\d\}')).map(RegExp.escape).join('.*')}\$',
        dotAll: true,
      ),
];

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  const windows = [
    (name: 'a wide window', size: Size(1440, 900), phone: false),
    (name: 'a small window', size: Size(680, 520), phone: false),
    // The largest screen of a telephone, and one of the smallest.
    (name: 'a telephone', size: Size(932, 430), phone: true),
    (name: 'a small telephone', size: Size(667, 375), phone: true),
  ];

  for (final choice in LanguageChoice.values) {
    if (choice == LanguageChoice.device) continue;
    for (final window in windows) {
      testWidgets('${choice.name}, ${window.name}: everything fits, and '
          'nothing is left in French', (tester) async {
        await tester.runAsync(loadReviewFonts);
        debugTouchFirstOverride = window.phone;
        addTearDown(() => debugTouchFirstOverride = null);
        final language = languageOf(choice);
        final french = _frenchNotSaid(language);
        // The names of other languages, and what is the child's own.
        const own = {'Français', 'Color'};
        final store = StudioOptionsStore.memory(
          StudioOptions(language: choice, level: InterfaceLevel.full),
        );
        addTearDown(store.dispose);
        final studio = StudioDriver(
          tester,
          options: store,
          gallery: MemoryGallery(),
        );
        await studio.start(size: window.size, phone: window.phone);
        await tester.pumpAndSettle();
        expect(appLanguage.value, language);

        void look(String where) {
          expect(tester.takeException(), isNull, reason: where);
          final shown = <String>{
            for (final text in tester.widgetList<Text>(find.byType(Text)))
              text.data ?? text.textSpan?.toPlainText() ?? '',
            for (final button in tester.widgetList<GaletButton>(
              find.byType(GaletButton),
            ))
              button.label,
            for (final tile in tester.widgetList<GaletTile>(
              find.byType(GaletTile),
            ))
              tile.name,
          };
          // No name is cut.
          for (final text in tester.renderObjectList<RenderParagraph>(
            find.byType(RichText),
          )) {
            expect(
              text.didExceedMaxLines,
              isFalse,
              reason: '$where: « ${text.text.toPlainText()} » is cut',
            );
          }
          for (final text in shown) {
            if (own.contains(text)) continue;
            final left = french.where((sentence) => sentence.hasMatch(text));
            expect(left, isEmpty, reason: '$where: « $text »');
          }
        }

        Future<void> close() async {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }

        look('the studio');
        await studio.openMyDrawing();
        look('My drawing');
        final menu = find.byKey(const Key('closePhoneMenu'));
        if (menu.evaluate().isNotEmpty) {
          await tester.tap(menu);
          await tester.pumpAndSettle();
        }
        await studio.closePanel();
        for (final tool in [
          'tool-stroke',
          'tool-line',
          'tool-rectangle',
          'tool-text',
          'tool-fill',
          'tool-eraser',
          'tool-select',
          'tool-magic',
          'tool-stamp',
        ]) {
          await studio.tap(tool);
          look(tool);
          await studio.closePanel();
        }
        for (final (key, title) in [
          ('newProject', 'Choisis la forme de ta feuille'),
          ('openGallery', 'Mes dessins'),
          ('drawingIdea', 'Une idée ?'),
          ('exportImage', 'Emporter ton dessin'),
          ('showHelp', 'Comment faire ?'),
          ('aboutColor', 'Confidentialité'),
          ('openOptions', 'Options'),
          ('layersButton', 'Mes calques'),
          ('openUniverses', 'Choisis ton univers'),
        ]) {
          await studio.tap(key);
          expect(find.text(tr(title)), findsWidgets, reason: key);
          look(key);
          if (key == 'openOptions') {
            await tester.pump(OptionsDialog.settling);
            await studio.tap('allLanguages');
            expect(find.byKey(const Key('allLanguages')), findsNothing);
            look('all the languages');
          }
          await close();
        }
        await studio.finish();
        appLanguage.value = AppLanguage.french;
      }, skip: !available);
    }
  }
}

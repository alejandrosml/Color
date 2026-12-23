// SPDX-License-Identifier: MIT
// « Color parle » (Color 1.5): what is said, and when; and that nothing at
// all is said, nor listened to, while the option is off. The voice here is a
// list of sentences: the machines of the tests have none.
import 'dart:async';
import 'dart:io';

import 'package:edupaint_flutter_study/language.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:edupaint_flutter_study/voice.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/studio_driver.dart';

class _Heard implements SpeakingVoice {
  _Heard({this.has = true});
  final bool has;
  final sentences = <String>[];
  int stops = 0;
  @override
  Future<bool> ready(AppLanguage language) async => has;
  @override
  void say(String text, AppLanguage language) => sentences.add(text);
  @override
  void stop() => stops++;
}

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  Finder key(String name) => find.byKey(Key(name));

  test('a name is said without its shortcut nor its details', () {
    expect(
      spokenName('Tampon Étoile · choisir un autre tampon'),
      'Tampon Étoile',
    );
    expect(spokenName('Annuler (⌘Z)'), 'Annuler');
    expect(spokenName('Rétablir (Ctrl+Maj+Z)'), 'Rétablir');
    expect(spokenName('Une forme (ronde)'), 'Une forme (ronde)');
    expect(
      spokenSentence(['Pinceau', ' ', 'Choisis ta couleur et dessine !']),
      'Pinceau. Choisis ta couleur et dessine !',
    );
    expect(
      spokenSentence(['ブラシ', '色を選んで描いてね！', '「おしまい。」']),
      'ブラシ. 色を選んで描いてね！ 「おしまい。」',
    );
    expect(spokenSentence(['Pose « Mes tampons »']), 'Pose « Mes tampons »');
    expect(spokenSentence(['Choose “My stamps”']), 'Choose “My stamps”.');
  });

  Future<(StudioDriver, _Heard, StudioOptionsStore)> open(
    WidgetTester tester,
    StudioOptions options, {
    bool has = true,
  }) async {
    final store = StudioOptionsStore.memory(options);
    addTearDown(store.dispose);
    final heard = _Heard(has: has);
    final studio = StudioDriver(tester, options: store, voice: heard);
    await studio.start(size: const Size(1280, 800));
    await tester.pump(const Duration(seconds: 1));
    heard.sentences.clear();
    return (studio, heard, store);
  }

  testWidgets(
    'the name of a tool and its advice, of a colour, of a dialog and its idea',
    (tester) async {
      final (studio, heard, _) = await open(
        tester,
        const StudioOptions(speaks: true),
      );
      // As a screen shows them: what opens is there before it is read.
      Future<void> frames() async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      Future<List<String>> after(String name) async {
        heard.sentences.clear();
        await tester.tap(key(name));
        await frames();
        await tester.pump(const Duration(seconds: 5));
        return heard.sentences;
      }

      expect(await after('tool-eraser'), [
        'Gomme. Frotte là où tu veux effacer.',
      ]);
      expect(await after('color-3370d1'), ['Bleu.']);
      // The tool in hand already: its name only.
      expect(await after('tool-eraser'), ['Gomme.']);
      // A dialog too long to be read is named.
      heard.sentences.clear();
      await studio.tap('newProject');
      await frames();
      expect(
        heard.sentences.last,
        'Choisis la forme de ta feuille. Ton papier. Ou une page à colorier.',
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      // An idea: the title of its dialog, then the idea itself, and the next.
      heard.sentences.clear();
      await studio.tap('drawingIdea');
      await frames();
      String idea() => tester.widget<Text>(key('ideaSentence')).data!;
      expect(heard.sentences.last, 'Une idée ? ${idea()}');
      expect(await after('anotherIdea'), ['Une autre. ${idea()}']);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await studio.finish();
    },
    skip: !available,
  );

  testWidgets('switched on in the options: a trial, or why there is none', (
    tester,
  ) async {
    for (final has in [true, false]) {
      final (studio, heard, store) = await open(
        tester,
        const StudioOptions(),
        has: has,
      );
      await studio.openOptions();
      await tester.ensureVisible(key('optionSpeaks'));
      await tester.pumpAndSettle();
      await tester.tap(key('optionSpeaks'));
      await tester.pumpAndSettle();
      expect(store.value.speaks, isTrue);
      expect(
        find.textContaining('n’a pas de voix'),
        has ? findsNothing : findsOneWidget,
      );
      expect(
        heard.sentences.contains(
          'Bonjour ! Maintenant, je dis le nom des boutons.',
        ),
        has,
      );
      await studio.tap('closeOptions');
      await studio.finish();
    }
  }, skip: !available);

  testWidgets('a pointer that rests on a button hears its name, once', (
    tester,
  ) async {
    final (studio, heard, _) = await open(
      tester,
      const StudioOptions(speaks: true),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(640, 2));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(key('tool-fill')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(heard.sentences, isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(heard.sentences, ['Remplir.']);
    await tester.pump(const Duration(seconds: 3));
    expect(heard.sentences, hasLength(1));
    // Pressed then: the advice alone, its name was just said.
    await mouse.down(tester.getCenter(key('tool-fill')));
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(heard.sentences.last, 'Clique sur une zone pour la remplir.');
    // On the sheet there is nothing to name.
    heard.sentences.clear();
    await mouse.moveTo(studio.sheetCenter);
    await tester.pump(const Duration(seconds: 2));
    expect(heard.sentences, isEmpty);
    await studio.finish();
  }, skip: !available);

  testWidgets(
    'off, nothing is said and no name is looked for',
    (tester) async {
      final (studio, heard, store) = await open(tester, const StudioOptions());
      int handles() =>
          SemanticsBinding.instance.debugOutstandingSemanticsHandles;
      final before = handles();
      await tester.tap(key('tool-eraser'));
      await tester.pump(const Duration(seconds: 1));
      expect(heard.sentences, isEmpty);
      // Switched on then off, it is silent again.
      unawaited(store.change(store.value.copyWith(speaks: true)));
      await tester.pump();
      await tester.tap(key('tool-stroke'));
      await tester.pump(const Duration(seconds: 1));
      expect(heard.sentences, hasLength(1));
      expect(handles(), before + 1);
      unawaited(store.change(store.value.copyWith(speaks: false)));
      await tester.pump();
      expect(heard.stops, 1);
      expect(handles(), before);
      await tester.tap(key('tool-eraser'));
      await tester.pump(const Duration(seconds: 1));
      expect(heard.sentences, hasLength(1));
      await studio.finish();
    },
    semanticsEnabled: false,
    skip: !available,
  );

  test(
    'the voice of the core is asked first, the runner when it has none',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('org.edupaint/voice.trial');
      final asked = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            asked.add(call);
            return true;
          });
      final said = <(int, String)>[];
      final core = SystemVoice(
        channel: channel,
        coreReady: (language) async => language == 0 ? 0 : 2,
        coreSay: (language, text) {
          said.add((language, text));
          return 0;
        },
        coreStop: () {},
      );
      expect(await core.ready(AppLanguage.french), isTrue);
      expect(await core.ready(AppLanguage.english), isFalse);
      core.say('Bonjour', AppLanguage.french);
      expect(said, [(0, 'Bonjour')]);
      expect(asked, isEmpty);
      final runner = SystemVoice(
        channel: channel,
        coreReady: (_) async => 1,
        coreSay: (_, _) => 1,
        coreStop: () => fail('The runner speaks.'),
      );
      expect(await runner.ready(AppLanguage.english), isTrue);
      runner
        ..say('Hello', AppLanguage.english)
        ..stop();
      await Future<void>.delayed(Duration.zero);
      expect(asked.map((call) => call.method), ['ready', 'say', 'stop']);
      expect(asked[1].arguments, {'text': 'Hello', 'language': 'en-GB'});
    },
  );
}

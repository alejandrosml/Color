// SPDX-License-Identifier: MIT
// The keyboard on the screen in each language (Color 1.5): three pages of
// three rows, one key for each character, a word for each sign — and the
// languages where a key changes the character before it, as Japanese and
// Korean do.
import 'dart:io';

import 'package:edupaint_flutter_study/language.dart';
import 'package:edupaint_flutter_study/languages/hangul.dart';
import 'package:edupaint_flutter_study/languages/language_pack.dart';
import 'package:edupaint_flutter_study/screen_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/font_coverage.dart';

const _ofTheDevice = {
  AppLanguage.japanese,
  AppLanguage.korean,
  AppLanguage.simplifiedChinese,
  AppLanguage.traditionalChinese,
};

/// [keys] typed one after the other on [plan], as the keyboard does it.
String typed(KeyboardPlan plan, String keys) {
  var text = '';
  for (final key in keys.characters) {
    final (replaced, by) = plan.joined?.call(text, key) ?? (0, key);
    text = text.substring(0, text.length - replaced) + by;
  }
  return text;
}

void main() {
  for (final language in AppLanguage.values) {
    final plan = language.pack.keyboard;
    test('the keys in ${language.ownName}', () {
      for (final page in [plan.letters, plan.accents, plan.signs]) {
        expect(page, hasLength(3));
        for (final row in page) {
          expect(row.characters.length, lessThanOrEqualTo(10), reason: row);
        }
        // One key for each character: a key is found by it.
        final keys = page.join().characters.toList();
        expect(keys.toSet(), hasLength(keys.length), reason: '$page');
        // After the capitals too.
        final shifted = keys.map(plan.shifted).toSet();
        expect(shifted, hasLength(keys.length), reason: '$page');
      }
      // A screen reader says a word for every sign, and no word is for a
      // sign the keyboard does not have.
      final all = [
        ...plan.letters,
        ...plan.accents,
        ...plan.signs,
      ].join().characters.toSet();
      final letter = RegExp(r'^[\p{L}\p{N}]$', unicode: true);
      expect(
        all
            .where((key) => !letter.hasMatch(key))
            .toSet()
            .difference(plan.names.keys.toSet()),
        isEmpty,
      );
      expect(plan.names.keys.toSet().difference(all), isEmpty);
      // Two signs of one page are not called the same.
      for (final page in [plan.letters, plan.accents, plan.signs]) {
        final names = [
          for (final key in page.join().characters) ?plan.names[key],
        ];
        expect(names.toSet(), hasLength(names.length), reason: '$names');
      }
    });
  }

  test('the font of the sheet has the signs of the keys', () {
    // Japanese, Korean and Chinese take the fonts of the device: Color would
    // be several times as large with theirs.
    final font = FontCoverage(File('fonts/DejaVuSans.ttf').readAsBytesSync());
    for (final language in AppLanguage.values) {
      if (_ofTheDevice.contains(language)) continue;
      final plan = language.pack.keyboard;
      final keys = [...plan.letters, ...plan.accents, ...plan.signs].join();
      expect(
        font.missing(keys + keys.characters.map(plan.shifted).join()),
        isEmpty,
        reason: language.name,
      );
    }
  });

  test('Korean letters make syllables', () {
    for (final (keys, text) in [
      ('ㄱㅏㅇ', '강'),
      ('ㄱㅏㅇㅇㅏㅈㅣ', '강아지'),
      ('ㄱㅗㅇㅑㅇㅇㅣ', '고양이'),
      // The final consonant goes to the vowel that follows it.
      ('ㄴㅏㅂㅣ', '나비'),
      ('ㄷㅏㄹㄱ', '닭'),
      ('ㄷㅏㄹㄱㅏ', '달가'),
      // Two vowels, two final consonants.
      ('ㄱㅗㅏ', '과'),
      ('ㅅㅏㄱㅗㅏ', '사과'),
      ('ㅇㅡㅣㅈㅏ', '의자'),
      ('ㅇㅓㅄ', '없'),
      ('ㅇㅓㅂㅅ', '없'),
      ('ㅇㅣㅆㄷㅏ', '있다'),
      ('ㅃㅏㅇ', '빵'),
      // Consonants no syllable ends with begin the next one.
      ('ㅇㅏㅃㅏ', '아빠'),
      ('ㅇㅗㅃㅏ', '오빠'),
      // What makes no syllable stays as it is.
      ('ㅋㅋㅋ', 'ㅋㅋㅋ'),
      ('ㅏㅏ', 'ㅏㅏ'),
      ('a1ㅏ', 'a1ㅏ'),
    ]) {
      expect(typed(AppLanguage.korean.pack.keyboard, keys), text);
    }
    expect(joinHangul('', 'ㅏ'), (0, 'ㅏ'));
    // Every syllable there is comes from its letters.
    const initials = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
    const vowels = [
      ...['ㅏ', 'ㅐ', 'ㅑ', 'ㅒ', 'ㅓ', 'ㅔ', 'ㅕ', 'ㅖ', 'ㅗ', 'ㅗㅏ', 'ㅗㅐ', 'ㅗㅣ'],
      ...['ㅛ', 'ㅜ', 'ㅜㅓ', 'ㅜㅔ', 'ㅜㅣ', 'ㅠ', 'ㅡ', 'ㅡㅣ', 'ㅣ'],
    ];
    const finals = [
      ...['', 'ㄱ', 'ㄲ', 'ㄱㅅ', 'ㄴ', 'ㄴㅈ', 'ㄴㅎ', 'ㄷ', 'ㄹ', 'ㄹㄱ', 'ㄹㅁ'],
      ...['ㄹㅂ', 'ㄹㅅ', 'ㄹㅌ', 'ㄹㅍ', 'ㄹㅎ', 'ㅁ', 'ㅂ', 'ㅂㅅ', 'ㅅ', 'ㅆ'],
      ...['ㅇ', 'ㅈ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ'],
    ];
    var code = 0xac00;
    for (final initial in initials.characters) {
      for (final vowel in vowels) {
        for (final last in finals) {
          expect(
            typed(AppLanguage.korean.pack.keyboard, '$initial$vowel$last'),
            String.fromCharCode(code++),
          );
        }
      }
    }
    expect(code, 0xd7a4);
  });

  test('Japanese marks change the kana before them', () {
    final plan = AppLanguage.japanese.pack.keyboard;
    for (final (keys, text) in [
      ('か゛', 'が'),
      ('つ゛', 'づ'),
      ('は゛', 'ば'),
      ('は゜', 'ぱ'),
      ('カ゛', 'ガ'),
      ('ホ゜', 'ポ'),
      ('り゛', 'り゛'),
      ('か゜', 'か゜'),
      ('゛', '゛'),
      ('そ゛う', 'ぞう'),
    ]) {
      expect(typed(plan, keys), text);
    }
    expect('あんっー'.characters.map(plan.shifted).join(), 'アンッー');
    // Every hiragana has its key, the marked ones by two keys.
    final keys = {...plan.letters, ...plan.accents}.join();
    for (var code = 0x3042; code <= 0x3093; code++) {
      final kana = String.fromCharCode(code);
      if ('ゎゐゑ'.contains(kana)) continue;
      expect(
        keys.contains(kana) ||
            keys.characters.any(
              (key) =>
                  typed(plan, '$key゛') == kana || typed(plan, '$key゜') == kana,
            ),
        isTrue,
        reason: kana,
      );
    }
  });

  testWidgets('the keys on the screen join what they write', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    addTearDown(() => appLanguage.value = AppLanguage.french);
    Future<void> press(List<String> names) async {
      for (final name in names) {
        await tester.tap(find.byKey(Key(name)));
        await tester.pump();
      }
    }

    for (final (language, keys, text) in [
      (
        AppLanguage.korean,
        ['key-ㄱ', 'key-ㅗ', 'key-ㅏ', 'key-ㅈ', 'key-ㅏ', 'key-erase', 'key-ㅈ'],
        // « Effacer » takes the whole syllable.
        '괒',
      ),
      (
        AppLanguage.japanese,
        [
          'key-capitals',
          'key-ハ',
          'keys-accents',
          'key-゜',
          'keys-letters',
          'key-た',
        ],
        'パた',
      ),
      (AppLanguage.russian, ['key-capitals', 'key-Д', 'key-а'], 'Да'),
      (
        AppLanguage.simplifiedChinese,
        ['keys-accents', 'key-爱', 'keys-letters', 'key-a'],
        '爱a',
      ),
    ]) {
      appLanguage.value = language;
      controller.clear();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(controller: controller, autofocus: true),
                ScreenKeyboard(
                  key: ValueKey(language),
                  controller: controller,
                  limit: 280,
                  onChanged: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await press(keys);
      expect(controller.text, text, reason: language.name);
    }
  });
}

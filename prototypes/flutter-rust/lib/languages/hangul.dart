// SPDX-License-Identifier: MIT
// A Korean syllable is written letter by letter: ㄱ, ㅏ, ㅇ make 강. A system
// keyboard joins them; the one on the screen (screen_keyboard.dart) does it
// here, by the arithmetic of Unicode (chapter 3.12): a syllable is an initial
// consonant, a vowel, and perhaps a final one.

const _initials = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
const _vowels = 'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ';
// The place 0 is that of no final consonant.
const _finals = ' ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ';

/// Two letters that are written as one, by the two.
const _pairs = {
  'ㅗㅏ': 'ㅘ',
  'ㅗㅐ': 'ㅙ',
  'ㅗㅣ': 'ㅚ',
  'ㅜㅓ': 'ㅝ',
  'ㅜㅔ': 'ㅞ',
  'ㅜㅣ': 'ㅟ',
  'ㅡㅣ': 'ㅢ',
  'ㄱㅅ': 'ㄳ',
  'ㄴㅈ': 'ㄵ',
  'ㄴㅎ': 'ㄶ',
  'ㄹㄱ': 'ㄺ',
  'ㄹㅁ': 'ㄻ',
  'ㄹㅂ': 'ㄼ',
  'ㄹㅅ': 'ㄽ',
  'ㄹㅌ': 'ㄾ',
  'ㄹㅍ': 'ㄿ',
  'ㄹㅎ': 'ㅀ',
  'ㅂㅅ': 'ㅄ',
};

const _first = 0xac00;
const _last = 0xd7a3;

String _syllable(int initial, int vowel, [int last = 0]) =>
    String.fromCharCode(_first + (initial * 21 + vowel) * 28 + last);

/// What [letter] becomes when it is typed after [before]: how many
/// characters before it are replaced (none, or one), and by what.
(int, String) joinHangul(String before, String letter) {
  final alone = (0, letter);
  if (before.isEmpty) return alone;
  final previous = before[before.length - 1];
  final vowel = _vowels.indexOf(letter);
  final code = previous.codeUnitAt(0);

  if (code < _first || code > _last) {
    // After a letter that waits for the others of its syllable.
    final initial = _initials.indexOf(previous);
    if (vowel >= 0 && initial >= 0) return (1, _syllable(initial, vowel));
    final pair = vowel >= 0 ? _pairs['$previous$letter'] : null;
    return pair == null ? alone : (1, pair);
  }

  final place = code - _first;
  final initial = place ~/ (21 * 28);
  final middle = place ~/ 28 % 21;
  final last = place % 28;
  if (vowel < 0) {
    // A consonant ends the syllable, alone or with the one that ended it.
    final ending = last == 0 ? letter : _pairs['${_finals[last]}$letter'];
    final at = ending == null ? -1 : _finals.indexOf(ending);
    return at <= 0 ? alone : (1, _syllable(initial, middle, at));
  }
  if (last == 0) {
    final pair = _pairs['${_vowels[middle]}$letter'];
    return pair == null
        ? alone
        : (1, _syllable(initial, _vowels.indexOf(pair)));
  }
  // A vowel takes the consonant that ended the syllable before: 강 + ㅏ is
  // 가아, and 닭 + ㅏ is 달가.
  final ending = _finals[last];
  for (final MapEntry(key: two, value: one) in _pairs.entries) {
    if (one != ending) continue;
    return (
      1,
      _syllable(initial, middle, _finals.indexOf(two[0])) +
          _syllable(_initials.indexOf(two[1]), vowel),
    );
  }
  return (
    1,
    _syllable(initial, middle) + _syllable(_initials.indexOf(ending), vowel),
  );
}

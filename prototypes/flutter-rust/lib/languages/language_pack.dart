// SPDX-License-Identifier: MIT
// What Color must know of a language to speak it (Color 1.5): one file of
// this folder for each. The sentences are in a table, by those of the code,
// which is written in French; the rest is what a table of sentences cannot
// say: a plural, a date, the keys of a keyboard, a whole page.

/// The keys of the keyboard on the screen (screen_keyboard.dart), in one
/// language: three pages of three rows, of ten keys at most.
class KeyboardPlan {
  const KeyboardPlan({
    required this.letters,
    required this.accents,
    required this.signs,
    required this.names,
    this.lettersLabel = 'abc',
    this.accentsLabel = 'éàç',
    this.shifted = _capital,
    this.joined,
  });

  /// The letters of the language, those of its second page — accents, other
  /// letters —, and the digits with the signs.
  final List<String> letters;
  final List<String> accents;
  final List<String> signs;

  /// What a screen reader says for the keys whose sign is not a word.
  final Map<String, String> names;

  /// What is written on the keys that open the first two pages.
  final String lettersLabel;
  final String accentsLabel;

  /// What a key writes after the key of the capitals.
  final String Function(String character) shifted;

  /// What [character] becomes when it is typed after [before]: how many
  /// code units before it are replaced, and by what. Null where a character
  /// is only added, as in most languages.
  final (int, String) Function(String before, String character)? joined;

  static String _capital(String character) => character.toUpperCase();
}

/// Everything Color says in one language.
class LanguagePack {
  const LanguagePack({
    required this.words,
    required this.undo,
    required this.thisComputer,
    required this.thisDevice,
    required this.elements,
    required this.monthTitle,
    required this.savedMoment,
    required this.touchWords,
    required this.keyboard,
    required this.legalese,
    required this.privacyPolicy,
    this.stampNames = const {},
    this.fonts = const [],
  });

  /// The sentences, by the French ones of the code; none for the French.
  final Map<String, String> words;

  /// « Annuler » undoes in the menu Édition; elsewhere it closes a dialog,
  /// which most languages say with another word.
  final String undo;

  /// Where the drawings are kept, in « … dans le dossier de Color sur … »:
  /// on a computer, on a tablet or a telephone.
  final String thisComputer;
  final String thisDevice;

  /// « 3 éléments ».
  final String Function(int count) elements;

  /// The title of the drawings of a month: « Décembre 2026 ».
  final String Function(DateTime moment) monthTitle;

  /// When a drawing was saved: « hier à 9 h 30 ». [today] is true that very
  /// day, false the day after, null later; [thisYear], when the year of the
  /// moment is the one of now.
  final String Function(
    DateTime moment, {
    required bool? today,
    required bool thisYear,
  })
  savedMoment;

  /// The words of the mouse, and what a finger does instead.
  final List<(String, String)> touchWords;

  final KeyboardPlan keyboard;

  /// Under which terms Color is given, on the page of the licences.
  final String legalese;

  /// The privacy policy, as « À propos » shows it.
  final String privacyPolicy;

  /// The name of a stamp whose French name says something else elsewhere in
  /// the interface, where the two are not one word: « Soleil » and « Rose »
  /// are colours too.
  final Map<String, String> stampNames;

  /// The fonts of the systems that draw its letters where those of Color do
  /// not have them, the best one first: Apple's, Microsoft's, then those of
  /// Android and Linux. One character may be drawn in several ways, by the
  /// country: a Japanese text must not take the letters of a Chinese one.
  final List<String> fonts;
}

/// « 14:05 », as most languages write an hour.
String clockOf(DateTime moment) =>
    '${moment.hour}:${moment.minute.toString().padLeft(2, '0')}';

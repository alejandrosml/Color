// SPDX-License-Identifier: MIT
// Small rules of writing shared by the panels: the plurals, the months, the
// moments, each as the language of the interface has them (languages/), and
// the spaces of French.
import 'language.dart';

/// « 0 élément », « 1 élément », « 2 éléments ».
String elementCount(int count) => languagePack.elements(count);

/// « Décembre 2026 », « Diciembre de 2026 » : the title of the drawings of a
/// month.
String monthName(DateTime moment) => languagePack.monthTitle(moment);

/// French typography on a card of the decor: the space before « : », « ! »,
/// « ? » and « ; », and inside guillemets, does not break, so a mark is
/// never alone at the start of a line. It is the no-break space that every
/// font of the interface has (Atkinson Hyperlegible has no narrow one). A
/// text of another language, which has no such space, is given back as it is.
String keptTogether(String text) => text.replaceAllMapped(
  RegExp(r' ([:!?;»])|(«) '),
  (found) => found[1] != null ? '\u00a0${found[1]}' : '${found[2]}\u00a0',
);

/// When a drawing was saved, as a child would say it: « aujourd’hui à
/// 14 h 05 », « hier à 9 h 30 », « le 1er octobre à 8 h 00 », and with its
/// year when that is not the year of [now]. Both moments are taken as given:
/// pass local times. The hour is written with no-break spaces: it is never
/// cut in two at the end of a line.
String savedMoment(DateTime moment, {required DateTime now}) =>
    languagePack.savedMoment(
      moment,
      today: _isToday(moment, now),
      thisYear: moment.year == now.year,
    );

/// Where [moment] is seen from [now]: that very day, the day before, or
/// earlier (null).
bool? _isToday(DateTime moment, DateTime now) {
  final day = DateTime(moment.year, moment.month, moment.day);
  if (day == DateTime(now.year, now.month, now.day)) return true;
  return day == DateTime(now.year, now.month, now.day - 1) ? false : null;
}

// SPDX-License-Identifier: MIT
// Small rules of written French shared by the panels, and of the other
// languages when the interface speaks one of them (Color 1.1): the plurals,
// the months, the moments.
import 'language.dart';

/// « 0 élément », « 1 élément », « 2 éléments » : in French the plural starts
/// at two; in the other languages, « 0 elements », « 1 element ».
String elementCount(int count) => inLanguage(
  french: '$count élément${count > 1 ? 's' : ''}',
  english: '$count element${count == 1 ? '' : 's'}',
  spanish: '$count elemento${count == 1 ? '' : 's'}',
  portuguese: '$count elemento${count == 1 ? '' : 's'}',
);

const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

const _spanishMonths = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

const _portugueseMonths = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

/// « Décembre 2026 », « Diciembre de 2026 » : the title of the drawings of a
/// month.
String monthName(DateTime moment) {
  final month = inLanguage(
    french: _months,
    english: _englishMonths,
    spanish: _spanishMonths,
    portuguese: _portugueseMonths,
  )[moment.month - 1];
  final of = inLanguage(
    french: ' ',
    english: ' ',
    spanish: ' de ',
    portuguese: ' de ',
  );
  return '${month[0].toUpperCase()}${month.substring(1)}$of${moment.year}';
}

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
String savedMoment(DateTime moment, {required DateTime now}) => inLanguage(
  french: _frenchMoment,
  english: _englishMoment,
  spanish: _spanishMoment,
  portuguese: _portugueseMoment,
)(moment, now: now);

/// Where [moment] is seen from [now]: that very day, the day before, or
/// earlier (null).
bool? _isToday(DateTime moment, DateTime now) {
  final day = DateTime(moment.year, moment.month, moment.day);
  if (day == DateTime(now.year, now.month, now.day)) return true;
  return day == DateTime(now.year, now.month, now.day - 1) ? false : null;
}

String _clock(DateTime moment) =>
    '${moment.hour}:${moment.minute.toString().padLeft(2, '0')}';

String _frenchMoment(DateTime moment, {required DateTime now}) {
  final hour =
      '${moment.hour}\u00a0h\u00a0${moment.minute.toString().padLeft(2, '0')}';
  final today = _isToday(moment, now);
  if (today != null) return today ? 'aujourd’hui à $hour' : 'hier à $hour';
  final number = moment.day == 1 ? '1er' : '${moment.day}';
  final year = moment.year == now.year ? '' : ' ${moment.year}';
  return 'le $number ${_months[moment.month - 1]}$year à $hour';
}

const _englishMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// « today at 14:05 », « yesterday at 9:30 », « on 1 October at 8:00 »,
/// with its year when that is not the year of [now]: British English, as
/// the rest of the interface writes it.
String _englishMoment(DateTime moment, {required DateTime now}) {
  final hour = _clock(moment);
  final today = _isToday(moment, now);
  if (today != null) return today ? 'today at $hour' : 'yesterday at $hour';
  final year = moment.year == now.year ? '' : ' ${moment.year}';
  return 'on ${moment.day}\u00a0${_englishMonths[moment.month - 1]}$year '
      'at $hour';
}

/// « hoy a las 14:05 », « ayer a la 1:30 », « el 1 de octubre a las 8:00 »,
/// « el 3 de mayo de 2025 a las 9:15 ».
String _spanishMoment(DateTime moment, {required DateTime now}) {
  final hour = '${moment.hour == 1 ? 'a la' : 'a las'}\u00a0${_clock(moment)}';
  final today = _isToday(moment, now);
  if (today != null) return today ? 'hoy $hour' : 'ayer $hour';
  final year = moment.year == now.year ? '' : ' de ${moment.year}';
  return 'el ${moment.day}\u00a0de ${_spanishMonths[moment.month - 1]}$year '
      '$hour';
}

/// « hoje às 14:05 », « ontem à 1:30 », « a 1 de outubro às 8:00 », « a 3 de
/// maio de 2025 às 9:15 ».
String _portugueseMoment(DateTime moment, {required DateTime now}) {
  final hour = '${moment.hour == 1 ? 'à' : 'às'}\u00a0${_clock(moment)}';
  final today = _isToday(moment, now);
  if (today != null) return today ? 'hoje $hour' : 'ontem $hour';
  final year = moment.year == now.year ? '' : ' de ${moment.year}';
  return 'a ${moment.day}\u00a0de ${_portugueseMonths[moment.month - 1]}$year '
      '$hour';
}

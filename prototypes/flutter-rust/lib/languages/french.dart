// SPDX-License-Identifier: MIT
// The interface of Color in French (1.0): the language it is written in.
// The sentences are those of the code; here is what is more than a sentence.
import 'language_pack.dart';

const frenchPack = LanguagePack(
  words: {},
  undo: 'Annuler',
  thisComputer: 'cet ordinateur',
  thisDevice: 'cet appareil',
  elements: _elements,
  monthTitle: _monthTitle,
  savedMoment: _savedMoment,
  touchWords: _touchWords,
  keyboard: _keyboard,
  legalese: _legalese,
  privacyPolicy: _privacyPolicy,
);

// In French the plural starts at two: « 0 élément », « 1 élément ».
String _elements(int count) => '$count élément${count > 1 ? 's' : ''}';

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

String _monthTitle(DateTime moment) {
  final month = _months[moment.month - 1];
  return '${month[0].toUpperCase()}${month.substring(1)} ${moment.year}';
}

// « aujourd’hui à 14 h 05 », « hier à 9 h 30 », « le 1er octobre à 8 h 00 ».
String _savedMoment(
  DateTime moment, {
  required bool? today,
  required bool thisYear,
}) {
  final hour =
      '${moment.hour}\u00a0h\u00a0${moment.minute.toString().padLeft(2, '0')}';
  if (today != null) return today ? 'aujourd’hui à $hour' : 'hier à $hour';
  final number = moment.day == 1 ? '1er' : '${moment.day}';
  final year = thisYear ? '' : ' ${moment.year}';
  return 'le $number ${_months[moment.month - 1]}$year à $hour';
}

const _touchWords = [
  ('Clique encore dessus', 'Touche-le encore'),
  ('Clique deux fois sur', 'Touche deux fois'),
  ('Clique maintenant sur', 'Touche maintenant'),
  ('Clique dessus', 'Touche-le'),
  ('Clique sur', 'Touche'),
  ('clique sur', 'touche'),
  ('cliquer', 'toucher'),
  ('en cliquant', 'du doigt'),
  ('Clique', 'Touche'),
  ('clique', 'touche'),
  ('deux clics', 'deux appuis'),
  ('Un clic', 'Un appui'),
  ('un autre clic', 'un autre appui'),
  ('Souris ou stylet', 'Doigt ou stylet'),
];

const _keyboard = KeyboardPlan(
  // The keys of a French keyboard, in its order.
  letters: ['azertyuiop', 'qsdfghjklm', 'wxcvbn’-.,'],
  // The letters of the language first, then those of first names from
  // elsewhere.
  accents: ['éèêëàâùûüç', 'îïôöœæÿ«»…', 'áíóúñãõäìò'],
  signs: ['1234567890', '?!:;()+=♥★', '-×÷<>€%"/@'],
  names: {
    '’': 'apostrophe',
    '-': 'trait d’union',
    '.': 'point',
    ',': 'virgule',
    '?': 'point d’interrogation',
    '!': 'point d’exclamation',
    ':': 'deux-points',
    ';': 'point-virgule',
    '(': 'parenthèse ouvrante',
    ')': 'parenthèse fermante',
    '+': 'plus',
    '=': 'égale',
    '♥': 'cœur',
    '★': 'étoile',
    '«': 'guillemet ouvrant',
    '»': 'guillemet fermant',
    '…': 'points de suspension',
    '×': 'multiplié par',
    '÷': 'divisé par',
    '<': 'plus petit que',
    '>': 'plus grand que',
    '€': 'euro',
    '%': 'pour cent',
    '"': 'guillemet droit',
    '/': 'barre oblique',
    '@': 'arobase',
  },
);

const _legalese =
    'Color est un logiciel libre, publié sous la licence MIT : chacun peut '
    'l’utiliser, le copier, le modifier et le redistribuer, à condition de '
    'garder la mention de son auteur et de cette licence. Il est fourni sans '
    'aucune garantie.\n\n'
    'Ci-dessous, la licence de Color, puis celles de ce avec quoi il est '
    'fait : Flutter et ses paquets, les sons enregistrés, les polices des '
    'textes.';

const _privacyPolicy =
    'Color ne collecte aucune donnée. Il ne demande ni compte, ni nom, ni '
    'adresse, et il ne se connecte jamais à Internet : rien de ce que fait '
    'l’enfant ne quitte l’appareil.\n\n'
    'Ce que Color garde, et où. Les dessins que tu enregistres : sur un '
    'ordinateur, là où tu choisis de les ranger ; sur une tablette ou un '
    'téléphone, dans le dossier de Color sur cet appareil, qu’un adulte peut '
    'aussi ouvrir avec l’app Fichiers de l’iPhone et de l’iPad. Dans le '
    'dossier privé de Color : une petite image et une copie de chaque dessin '
    'enregistré, avec le moment où il l’a été, pour '
    '« Mes dessins » ; une copie '
    'de secours du dessin en cours, pour le retrouver après une interruption ; '
    'les options choisies, les dernières couleurs choisies, et les tampons '
    'que l’enfant a faits de ses dessins ; un petit journal des erreurs, '
    'sans le nom ni le contenu des dessins. Rien de tout '
    'cela n’est envoyé à personne : ni à '
    'l’auteur de Color, ni à Apple, ni à Google, ni à aucun autre service. '
    'Seule la sauvegarde de l’appareil lui-même (iCloud, Google), si un '
    'adulte l’a activée, peut en garder une copie.\n\n'
    'Ni publicité, ni mesure d’audience, ni suivi, ni bibliothèque d’un tiers '
    'qui en ferait. Color ne demande aucune autorisation pour lire autre chose '
    'que les fichiers que tu lui ouvres toi-même. Pour savoir si le pot de '
    'peinture peut fermer les petits trous, Color lit sur l’appareil le pays '
    'qu’il indique (sa région, son fuseau horaire, la boutique, la carte SIM '
    'et le réseau mobile) : ce pays n’est ni gardé ni envoyé. De même, pour '
    'la lumière du décor du bureau et son horloge, Color lit l’heure de '
    'l’appareil : elle n’est ni gardée ni envoyée.\n\n'
    'Imprimer. Quand tu imprimes, l’image du dessin va à l’imprimante que tu '
    'choisis, par le système de l’appareil.\n\n'
    'Effacer. Retirer une carte de « Mes dessins » efface sa copie ; sur une '
    'tablette ou un téléphone, le dessin retiré n’est pas effacé, il attend '
    'dans « Dessins retirés ». Supprimer Color de l’appareil efface tout son '
    'dossier privé — sur une tablette ou un téléphone, les dessins enregistrés '
    'avec lui. Les fichiers que tu as enregistrés ou exportés ailleurs restent '
    'à toi.\n\n'
    'Les enfants. Color est fait pour eux : il ne recueille rien sur eux, ni '
    'sur personne.\n\n'
    'Cette politique peut changer avec une nouvelle version de Color ; elle '
    'est toujours lisible ici, dans « À propos ». Dernière mise à jour : '
    '23 décembre 2026.';

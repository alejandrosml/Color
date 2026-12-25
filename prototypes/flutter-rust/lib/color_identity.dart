// SPDX-License-Identifier: MIT
// Who made Color, under which licence it is given, and what it does with
// data: what « À propos » says of it, kept in one place.
import 'language.dart';

/// The author of Color, as « © 2026 … » names them: in « À propos », on the
/// page of the licences, and in the LICENSE file of the sources. Written by
/// scripts/inscrire-l-auteur.py with the other places that name the author;
/// empty until the name is given, and then nothing names anyone.
const colorAuthor = 'Alejandro San Martin Lamas';

/// The year of the first public version.
const colorYear = 2026;

/// « © 2026 … », or nothing while [colorAuthor] is empty.
String get colorCopyright =>
    colorAuthor.isEmpty ? '' : '© $colorYear $colorAuthor';

/// Under which terms Color itself is given, on the page of the licences.
String get colorLegalese => languagePack.legalese;

/// The text of the MIT licence, as the LICENSE file of the sources gives
/// it, with the line that names the author.
String get colorLicenceText =>
    '${colorAuthor.isEmpty ? 'Copyright (c) $colorYear' : 'Copyright (c) $colorYear $colorAuthor'}\n\n'
    'Permission is hereby granted, free of charge, to any person obtaining a '
    'copy of this software and associated documentation files (the '
    '"Software"), to deal in the Software without restriction, including '
    'without limitation the rights to use, copy, modify, merge, publish, '
    'distribute, sublicense, and/or sell copies of the Software, and to permit '
    'persons to whom the Software is furnished to do so, subject to the '
    'following conditions:\n\n'
    'The above copyright notice and this permission notice shall be included '
    'in all copies or substantial portions of the Software.\n\n'
    'THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS '
    'OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF '
    'MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN '
    'NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, '
    'DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR '
    'OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE '
    'USE OR OTHER DEALINGS IN THE SOFTWARE.';

/// The address where the privacy policy and the help page are published
/// (GitHub Pages of the public repository, online since 27 October 2026).
/// Color shows it as text: it never opens a connection itself.
const colorSupportAddress = 'https://alejandrosml.github.io/Color/';

/// The privacy policy of Color, as « À propos » → « Confidentialité » shows
/// it (languages/) and as it is published beside the sources
/// (docs/publication/confidentialite.html, in each language of Color). They
/// say the same thing.
String get colorPrivacyPolicy => languagePack.privacyPolicy;

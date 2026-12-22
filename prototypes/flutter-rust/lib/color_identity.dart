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
String get colorLegalese => inLanguage(
  french:
      'Color est un logiciel libre, publié sous la licence MIT : chacun peut '
      'l’utiliser, le copier, le modifier et le redistribuer, à condition de '
      'garder la mention de son auteur et de cette licence. Il est fourni sans '
      'aucune garantie.\n\n'
      'Ci-dessous, la licence de Color, puis celles de ce avec quoi il est '
      'fait : Flutter et ses paquets, les sons enregistrés, les polices des '
      'textes.',
  english:
      'Color is free software, published under the MIT licence: anyone may '
      'use it, copy it, change it and give it away, as long as they keep '
      'the name of its author and this licence. It comes with no '
      'warranty at all.\n\n'
      'Below, the licence of Color, then those of what it is made with: '
      'Flutter and its packages, the recorded sounds, the fonts of the '
      'texts.',
  spanish:
      'Color es un programa libre, publicado con la licencia MIT: cualquiera '
      'puede usarlo, copiarlo, cambiarlo y regalarlo, siempre que conserve el '
      'nombre de su autor y esta licencia. Se entrega sin ninguna '
      'garantía.\n\n'
      'Debajo, la licencia de Color y después las de aquello con lo que está '
      'hecho: Flutter y sus paquetes, los sonidos grabados, las letras de los '
      'textos.',
  portuguese:
      'O Color é um programa livre, publicado com a licença MIT: qualquer '
      'pessoa pode usá-lo, copiá-lo, alterá-lo e dá-lo, desde que mantenha o '
      'nome do seu autor e esta licença. É entregue sem qualquer '
      'garantia.\n\n'
      'Em baixo, a licença do Color e depois as daquilo com que é feito: '
      'o Flutter e os seus pacotes, os sons gravados, as letras dos textos.',
);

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
/// it and as it is published beside the sources
/// (docs/publication/confidentialite.html, in each language of Color). They
/// say the same thing.
String get colorPrivacyPolicy => inLanguage(
  french: _frenchPrivacyPolicy,
  english: _englishPrivacyPolicy,
  spanish: _spanishPrivacyPolicy,
  portuguese: _portuguesePrivacyPolicy,
);

const _frenchPrivacyPolicy =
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
    'que l’enfant a faits de ses dessins. Rien de tout '
    'cela n’est envoyé à personne : ni à '
    'l’auteur de Color, ni à Apple, ni à Google, ni à aucun autre service.\n\n'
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
    '22 décembre 2026.';

const _englishPrivacyPolicy =
    'Color collects no data. It asks for no account, no name, no address, '
    'and it never connects to the Internet: nothing the child does leaves '
    'the device.\n\n'
    'What Color keeps, and where. The drawings you save: on a computer, '
    'wherever you choose to put them; on a tablet or a phone, in Color’s '
    'folder on this device, which a grown-up can also open with the Files app '
    'of the iPhone and the iPad. In Color’s private folder: a small picture and '
    'a copy of each saved drawing, with the moment it was saved, for “My '
    'drawings”; a '
    'backup copy of the drawing in '
    'progress, to find it again after an interruption; the options chosen, '
    'the last colours chosen, and the stamps the child made of its drawings. '
    'None of this is sent to anyone: not to the '
    'author of Color, not to Apple, not to Google, not to any other '
    'service.\n\n'
    'No advertising, no audience measurement, no tracking, and no third-party '
    'library that would do any of it. Color asks for no permission to read '
    'anything but the files you open in it yourself. To know whether the '
    'paint pot may close small gaps, Color reads on the device the country it '
    'gives (its region, its time zone, the store, the SIM card and the mobile '
    'network): that country is neither kept nor sent. Likewise, for the light '
    'of the desk scene and its clock, Color reads the time of the device: it '
    'is neither kept nor sent.\n\n'
    'Printing. When you print, the picture of the drawing goes to the printer '
    'you choose, through the system of the device.\n\n'
    'Deleting. Removing a card from “My drawings” deletes its copy; on a tablet '
    'or a phone, the removed drawing is not deleted, it waits in “Removed '
    'drawings”. Deleting '
    'Color from the device deletes its whole private folder — on a tablet or '
    'a phone, the saved drawings with it. The files you saved or exported '
    'elsewhere remain yours.\n\n'
    'Children. Color is made for them: it gathers nothing about them, or '
    'about anyone.\n\n'
    'This policy may change with a new version of Color; it can always be '
    'read here, in “About”. Last updated: 22 December 2026.';

const _spanishPrivacyPolicy =
    'Color no recoge ningún dato. No pide cuenta, ni nombre, ni dirección, y '
    'no se conecta nunca a Internet: nada de lo que hace el niño sale del '
    'dispositivo.\n\n'
    'Lo que Color guarda, y dónde. Los dibujos que guardas: en un ordenador, '
    'donde tú eliges ponerlos; en una tableta o un teléfono, en la carpeta de '
    'Color de este dispositivo, que un adulto también puede abrir con la app '
    'Archivos del iPhone y del iPad. En la carpeta privada de Color: una '
    'pequeña imagen y una copia de cada dibujo guardado, con el momento en que '
    'se guardó, para «Mis dibujos»; una copia de seguridad del dibujo en '
    'curso, para recuperarlo después de una interrupción; las opciones '
    'elegidas, los últimos colores elegidos y los sellos que el niño ha hecho '
    'con sus dibujos. Nada de todo esto se envía a nadie: ni al autor de '
    'Color, ni a Apple, ni a Google, ni a ningún otro servicio.\n\n'
    'Sin publicidad, sin medición de audiencia, sin seguimiento y sin ninguna '
    'biblioteca de terceros que lo haga. Color no pide permiso para leer nada '
    'más que los archivos que tú mismo abres. Para saber si el bote de pintura '
    'puede cerrar los huecos pequeños, Color lee en el dispositivo el país que '
    'este indica (su región, su zona horaria, la tienda, la tarjeta SIM y la '
    'red móvil): ese país ni se guarda ni se envía. Del mismo modo, para la '
    'luz del decorado de la mesa y su reloj, Color lee la hora del '
    'dispositivo: ni se guarda ni se envía.\n\n'
    'Imprimir. Cuando imprimes, la imagen del dibujo va a la impresora que '
    'eliges, a través del sistema del dispositivo.\n\n'
    'Borrar. Quitar una tarjeta de «Mis dibujos» borra su copia; en una '
    'tableta o un teléfono, el dibujo quitado no se borra, espera en «Dibujos '
    'quitados». Eliminar Color del dispositivo borra toda su carpeta privada '
    '— en una tableta o un teléfono, también los dibujos guardados. Los '
    'archivos que has guardado o exportado en otro sitio siguen siendo '
    'tuyos.\n\n'
    'Los niños. Color está hecho para ellos: no recoge nada sobre ellos, ni '
    'sobre nadie.\n\n'
    'Esta política puede cambiar con una nueva versión de Color; siempre se '
    'puede leer aquí, en «Acerca de». Última actualización: 22 de diciembre '
    'de 2026.';

const _portuguesePrivacyPolicy =
    'O Color não recolhe nenhum dado. Não pede conta, nem nome, nem morada, e '
    'nunca se liga à Internet: nada do que a criança faz sai do '
    'aparelho.\n\n'
    'O que o Color guarda, e onde. Os desenhos que guardas: num computador, '
    'onde escolheres pô-los; num tablet ou num telemóvel, na pasta do Color '
    'neste aparelho, que um adulto também pode abrir com a app Ficheiros do '
    'iPhone e do iPad. Na pasta privada do Color: uma pequena imagem e uma '
    'cópia de cada desenho guardado, com o momento em que o foi, para «Os meus '
    'desenhos»; uma cópia de segurança do desenho em curso, para o encontrar '
    'depois de uma interrupção; as opções escolhidas, as últimas cores '
    'escolhidas e os carimbos que a criança fez com os seus desenhos. Nada '
    'disto é enviado a ninguém: nem ao autor do Color, nem à Apple, nem à '
    'Google, nem a qualquer outro serviço.\n\n'
    'Sem publicidade, sem medição de audiência, sem seguimento e sem nenhuma '
    'biblioteca de terceiros que o faça. O Color não pede autorização para ler '
    'nada além dos ficheiros que tu próprio abres nele. Para saber se o balde '
    'de tinta pode fechar os pequenos buracos, o Color lê no aparelho o país '
    'que este indica (a sua região, o seu fuso horário, a loja, o cartão SIM e '
    'a rede móvel): esse país não é guardado nem enviado. Do mesmo modo, para '
    'a luz do cenário da mesa e o seu relógio, o Color lê a hora do aparelho: '
    'não é guardada nem enviada.\n\n'
    'Imprimir. Quando imprimes, a imagem do desenho vai para a impressora que '
    'escolheres, através do sistema do aparelho.\n\n'
    'Apagar. Retirar um cartão de «Os meus desenhos» apaga a sua cópia; num '
    'tablet ou num telemóvel, o desenho retirado não é apagado, espera em '
    '«Desenhos retirados». Eliminar o Color do aparelho apaga toda a sua pasta '
    'privada — num tablet ou num telemóvel, também os desenhos guardados. Os '
    'ficheiros que guardaste ou exportaste para outro sítio continuam a ser '
    'teus.\n\n'
    'As crianças. O Color é feito para elas: não recolhe nada sobre elas, nem '
    'sobre ninguém.\n\n'
    'Esta política pode mudar com uma nova versão do Color; pode sempre ser '
    'lida aqui, em «Acerca». Última atualização: 22 de dezembro de 2026.';

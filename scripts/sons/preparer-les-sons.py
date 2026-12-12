#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Prepare the recorded sounds of the Rust core of Color from their originals.

  python3 -I preparer-les-sons.py ORIGINALS [--check]

ORIGINALS is a folder holding the original files named in SOURCES below, as
downloaded from the URLs given there. Each one must have the SHA-256 written
beside it: an original that differs in any way is refused. A file taken from
an archive is read from the archive in memory, and checked too. For a sound
of Freesound, the file used is the preview in Ogg Vorbis that Freesound gives
to everyone: it hands the original only to a signed-in account, and nobody
signs in for this script.

A source is one original and the sounds cut from it. For each sound the
script decodes the original with FFmpeg, keeps one channel (the mean of all
of them), brings it to 44 100 Hz, takes the direct current away, cuts what
lies under 60 Hz — and, when the source asks for it, what lies above a
softening frequency —, keeps the segment given below, rises from silence and
falls back to it along smooth curves so that the first and the last samples
are exactly zero, bends the rare peaks that stand far above the rest when
the source asks for it, takes back what the samples would push to one side,
scales the sound and writes a mono 16-bit WAV file:
prototypes/native-swift-rust/core/sons/<key>.wav. A sound heard once is
scaled to the peak given below; the grains of a gesture — the brush, the
pencil, the eraser…, each heard over and over while the hand moves — are
scaled to the effective value given below, so that one follows the other at
the same loudness. The core compiles these files in. The script also writes
sons/PROVENANCE.md, which says where each sound comes from and what was done
to it, and sons/notices.txt, the credits the core hands to « À propos » →
« Licences ». Before writing anything it checks every sound against the rules
the tests of the core hold all sounds to, and stops on the first one that
breaks them.

--check   writes nothing; exit code 1 when a file is not what would be written

After decoding, every computation is an addition, a multiplication, a
division or a square root of Python floats, sines included (a short series
written here, never the mathematical library of the system): IEEE 754 makes
each of them exact to the last bit, and the result the same on every
machine. Originals without loss (WAV, FLAC) decode to the same numbers with
any FFmpeg; a compressed one (Ogg Vorbis) gives the same bytes with the same
FFmpeg, and --check says when another one does not.

One sound is kept as it was prepared: « choisir », from an archive of Kenney
that its site no longer hands to a program. When the archive is in the
folder, the sound is made again from it; when it is not, the file of the
core is kept if it is still the one described.

The originals are files from the Internet: run this script with python3 -I
from outside their folder, as above. Python 3.8 or later, ffmpeg and
ffprobe in the PATH. Nothing is downloaded here.
"""
from array import array
from pathlib import Path
import hashlib
import io
import json
import math
import struct
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
CORE = ROOT / 'prototypes/native-swift-rust/core'
OUTPUT = CORE / 'sons'
RATE = 44100
# Frames of a millisecond, as the tests of the core count them.
MS = RATE // 1000
MAX_FRAMES = RATE
HIGH_PASS_HZ = 60.0
RULE = '-' * 80
TAU = 6.283185307179586

# The rules of the tests of the core (src/sound/tests.rs), which every sound
# keeps to. No sound is louder than -16 dBFS, nor so soft that it would not
# be heard; none is shorter than a hundredth of a second.
CEILING = 5193
LEAST_PEAK = 1000
LEAST_FRAMES = 441
# The loudest 20 ms of a sound have an effective value of 500 at least, and
# its peak is at most ten times that: no sound is a lone spike in silence.
LOUD_FRAMES = 882
LOUDEST_AT_LEAST = 500
SPIKE = 10
# Between two neighbours, a sound never jumps by more than its peak (ten
# tenths), unless it is listed among the clicks of the tests.
STEP_TENTHS = 10
# The energy of a sound lies between 150 Hz and 7 000 Hz: as bright as a
# spray, never as a raw hiss (white noise is centred at 11 025 Hz).
LOWEST_CENTRE = 150.0
HIGHEST_CENTRE = 7000.0

# The only two licences a recording may come under: neither asks anything
# of Color. The tests of the core recognise them by these names.
CC0 = {
    'name': 'CC0 1.0 universel (transfert dans le domaine public)',
    'url': 'https://creativecommons.org/publicdomain/zero/1.0/deed.fr',
}
# A work its author put in the public domain without CC0, as Wikimedia
# Commons marks it.
PD_AUTHOR = {
    'name': 'domaine public, par la volonté de son auteur (PD-author)',
    'url': 'https://commons.wikimedia.org/wiki/Template:PD-author',
}


# The page of a sound of Freesound, and what its original is.
def freesound(user, number, original):
    return {
        'page': 'https://freesound.org/people/%s/sounds/%d/' % (user, number),
        'licence': CC0,
        'preview_of': original,
    }


# A sound of LaSonothèque, by Joseph SARDIN unless said otherwise: its page,
# and its file, in FLAC or, for the older ones, in Ogg Vorbis.
def sonotheque(page, number, title, file, sha256, author='Joseph SARDIN'):
    return {
        'page': 'https://lasonotheque.org/%s' % page,
        'url': 'https://lasonotheque.org/UPLOAD/%s/%s' % (file.rsplit('.', 1)[1], file),
        'original': file,
        'sha256': sha256,
        'licence': CC0,
        'credit': '« %s », enregistré par %s (LaSonothèque, son n° %d)' % (title, author, number),
        'credit_short': '« %s » de %s (LaSonothèque)' % (title, author),
    }


# The grains of a gesture: the contact, then two soft moments and two
# strong ones of the same gesture, each `length` seconds long. The contact
# is at the level of the strong ones, the soft ones a quarter quieter
# (−2,5 dB) unless `soft_share` says otherwise. Effective values on 16 bits.
# `roles` says what each one is: the contact, a soft grain, a strong one.
def grains(name, contact, soft, strong, level, roles, *, length=0.280, first=None, soft_share=0.75):
    sounds = [{'key': first or name, 'role': roles[0], 'segment': (contact, round(contact + length, 3)),
               'fade_in_ms': 3, 'fade_out_ms': 30, 'level': level}]
    for index, start in enumerate(soft + strong):
        strong_one = index >= len(soft)
        sounds.append({
            'key': '%s%d' % (name, index + 1),
            'role': roles[2] if strong_one else roles[1],
            'segment': (start, round(start + length, 3)),
            'fade_in_ms': 6,
            'fade_out_ms': 30,
            'level': level if strong_one else round(level * soft_share),
        })
    return sounds


SOURCES = [
    dict(freesound('Vrymaa', 753283, 'WAV, 48 kHz, 16 bits, mono, 52,4 s'), **{
        'tool': 'Pinceau rond, et Miroir de la Magie',
        'heard': 'un pinceau souple qui se pose sur une feuille, puis qu’on passe tout doucement, en longs traits',
        'why': 'Pris dans un enregistrement où l’on peint doucement sur du papier avec un pinceau souple, '
               'de près, sans bruit de fond ni réverbération : le début d’un trait de plus de quatre '
               'secondes, puis quatre moments pris au milieu de longs traits, deux légers et deux appuyés, '
               'pour que le son reste continu. Choisi le 9 décembre 2026, après deux écoutes de pinceaux, à '
               'la place du parchemin peint du même auteur. Adouci au-dessus de 6 000 Hz.',
        'credit': '« Paintbrush Hairbrush - Soft brush », enregistré par Vrymaa (Freesound, son n° 753283), '
                  'publié le 5 septembre 2024',
        'credit_short': '« Paintbrush Hairbrush - Soft brush » de Vrymaa (Freesound)',
        'url': 'https://cdn.freesound.org/previews/753/753283_13973196-hq.ogg',
        'original': '753283_13973196-hq.ogg',
        'sha256': '92884d60d9c3c12e21e417f614d22d594d590516767deb14aed2793c9653306e',
        'low_pass_hz': 6000.0,
        'crest': 6.5,
        'sounds': grains('pinceau', 21.680, [22.120, 23.710], [24.450, 2.750], 700,
                         ('le pinceau se pose', 'il glisse, léger', 'il glisse, appuyé'), first='trait'),
    }),
    dict(sonotheque('coloriage-au-feutre-s1426.html', 1426, 'Coloriage au feutre', '1426.flac',
                    'e00b0e176204571fdf57b849396881b45b1c930c8bf76b28a4a3f1701669f3b9'), **{
        'tool': 'Feutre',
        'heard': 'un feutre qui se pose, puis qui colorie une feuille en allers-retours rapides',
        'why': 'Une feuille qu’on colorie au feutre, enregistrée de près : le feutre qui repart après une '
               'pause, puis quatre moments du coloriage, deux légers et deux appuyés. Adouci au-dessus de '
               '8 000 Hz, où la pointe crissait.',
        'low_pass_hz': 8000.0,
        'crest': 6.5,
        'sounds': grains('feutre', 12.300, [3.460, 3.740], [17.100, 17.380], 760,
                         ('le feutre se pose', 'il colorie, léger', 'il colorie, appuyé')),
    }),
    dict(freesound('hanasmusic', 841413, 'WAV, 48 kHz, 24 bits, stéréo, 4,5 s'), **{
        'tool': 'Plume',
        'heard': 'une plume qui se pose, puis qui gratte le papier en écrivant',
        'why': 'Une plume à réservoir qui écrit, enregistrée de près : le premier trait d’un mot, puis '
               'quatre moments de l’écriture, deux légers et deux appuyés.',
        'credit': '« Fountainpen_Write_1_Texture », enregistré par hanasmusic (Freesound, son n° 841413), '
                  'publié le 9 janvier 2026',
        'credit_short': '« Fountainpen_Write_1_Texture » de hanasmusic (Freesound)',
        'url': 'https://cdn.freesound.org/previews/841/841413_10563897-hq.ogg',
        'original': '841413_10563897-hq.ogg',
        'sha256': 'f671b033a8249e113d163df83f5d39bef1650de98a3378d25dd4f6599b942784',
        'crest': 6.5,
        'sounds': grains('plume', 3.055, [0.620, 0.900], [3.400, 3.700], 650,
                         ('la plume se pose', 'elle écrit, légère', 'elle écrit, appuyée')),
    }),
    dict(sonotheque('craie-sur-tableau-noir-s0541.html', 541, 'Craie sur tableau noir', '0541.ogg',
                    'dfd6bc07453f546a327ddf74831f4afdcd62d6d0e182e11d878045cdfe8f9dce'), **{
        'tool': 'Craie',
        'heard': 'une craie qui tape puis gratte, trait après trait',
        'why': 'Des traits de craie sur un tableau noir : chaque extrait commence par le petit coup de la '
               'craie et finit dans son grattement, si bien qu’on l’entend tracer trait après trait tant '
               'qu’elle avance. Adouci au-dessus de 8 000 Hz ; les coups les plus secs sont arrondis.',
        'low_pass_hz': 8000.0,
        'crest': 9.0,
        'sounds': grains('craie', 5.530, [7.110, 13.400], [7.800, 12.250], 560,
                         ('la craie se pose', 'un trait léger', 'un trait appuyé')),
    }),
    dict(freesound('richwise', 476839, 'WAV, 48 kHz, 32 bits, stéréo, 14,0 s'), **{
        'tool': 'Aérographe',
        'heard': 'une bombe de peinture qui souffle tant qu’on appuie',
        'why': 'Une bombe de peinture enregistrée de près : le départ d’un jet, puis quatre moments du '
               'souffle, tous au même niveau : on l’entend tant qu’on appuie, que la main bouge ou non. '
               'Adouci au-dessus de 7 000 Hz : un souffle fin plutôt qu’une bombe.',
        'credit': '« spray can », enregistré par richwise (Freesound, son n° 476839), publié le 15 juillet 2019',
        'credit_short': '« spray can » de richwise (Freesound)',
        'url': 'https://cdn.freesound.org/previews/476/476839_1481531-hq.ogg',
        'original': '476839_1481531-hq.ogg',
        'sha256': '5cf483ebeab75033053b866aa7a12fb7438ab328a17cdd11b3bb3a0b946ad350',
        'low_pass_hz': 7000.0,
        'crest': 6.5,
        'sounds': grains('aerographe', 7.895, [8.400, 8.680], [8.960, 9.240], 560,
                         ('le jet part', 'le souffle', 'le souffle'), soft_share=1.0),
    }),
    dict(freesound('123jorre456', 46624, 'WAV, 48 kHz, 16 bits, stéréo, 21,7 s'), **{
        'tool': 'Ligne, Rectangle, Ovale, Formes et Aimant',
        'heard': 'un crayon de papier qui se pose, puis qui trace des traits rapides',
        'why': 'Des traits rapides au crayon de papier, enregistrés de près : le premier trait d’une série, '
               'puis quatre moments d’un griffonnage, deux légers et deux appuyés. Adouci au-dessus de '
               '8 000 Hz.',
        'credit': '« drawing fast lines with pencil on paper.wav », enregistré par 123jorre456 (Freesound, '
                  'son n° 46624), publié le 10 janvier 2008',
        'credit_short': '« drawing fast lines with pencil on paper » de 123jorre456 (Freesound)',
        'url': 'https://cdn.freesound.org/previews/46/46624_326544-hq.ogg',
        'original': '46624_326544-hq.ogg',
        'sha256': 'd23a003ad8580a0d992e0c9aeb0caa60743ffde15ad5846da8f672c2e1a5dc40',
        'low_pass_hz': 8000.0,
        'crest': 6.5,
        'sounds': grains('crayon', 1.955, [9.200, 9.480], [8.580, 8.860], 700,
                         ('le crayon se pose', 'il trace, léger', 'il trace, appuyé'), first='forme'),
    }),
    dict(freesound('Vrymaa', 753279, 'WAV, 48 kHz, 16 bits, mono, 20,4 s'), **{
        'tool': 'Gomme',
        'heard': 'une gomme qui se pose sur une feuille, puis qui la frotte en allers-retours',
        'why': 'Une gomme qui efface du papier, enregistrée de près et sans réverbération par l’auteur du '
               'pinceau : le départ d’un frottement, puis quatre moments d’un long gommage, deux légers '
               'et deux appuyés. Adouci au-dessus de 9 000 Hz.',
        'credit': '« Paper - Eraser », enregistré par Vrymaa (Freesound, son n° 753279), publié le '
                  '5 septembre 2024',
        'credit_short': '« Paper - Eraser » de Vrymaa (Freesound)',
        'url': 'https://cdn.freesound.org/previews/753/753279_13973196-hq.ogg',
        'original': '753279_13973196-hq.ogg',
        'sha256': 'f877563739a0a451a1f70869e04e7bd4a2585a82e69b470dad795fdc82b820c9',
        'low_pass_hz': 9000.0,
        'crest': 6.5,
        'sounds': grains('gomme', 6.005, [1.500, 1.780], [3.300, 3.580], 780,
                         ('la gomme se pose', 'elle frotte, légère', 'elle frotte, appuyée')),
    }),
    dict(sonotheque('chimes-papillon-4-s2090.html', 2090, 'Chimes "papillon" #4', '2090.flac',
                    '3cb74c0d1659b464e50b7ead0723e975007ec8a3635d8201671bbf4d8a46213e'), **{
        'tool': 'Magie : arc-en-ciel',
        'heard': 'de petites clochettes qui tintent tant que l’arc-en-ciel avance',
        'why': 'Un petit carillon décoratif : une clochette seule quand la magie se pose, puis quatre '
               'moments où toutes tintent ensemble, deux plus doux et deux plus vifs. Adouci au-dessus de '
               '10 000 Hz.',
        'low_pass_hz': 10000.0,
        'crest': 6.5,
        'sounds': grains('arcenciel', 4.585, [1.700, 2.100], [0.800, 1.100], 650,
                         ('une clochette tinte', 'elles tintent, doucement', 'elles tintent, vivement'),
                         length=0.300),
    }),
    dict(sonotheque('roseau-de-chine-5-s1815.html', 1815, 'Roseau de chine #5', '1815.flac',
                    '2b5274eb82a52f75e88eac828242ec2ee97c13f7697e5abb471d1396c4f62a9c'), **{
        'tool': 'Magie : herbe',
        'heard': 'des feuilles de roseau qui bruissent tant que l’herbe pousse',
        'why': 'Les feuilles d’un roseau de Chine (une eulalie) qu’on agite : le bruissement qui '
               'commence, puis quatre moments où il se poursuit, deux plus doux et deux plus forts. '
               'Adouci au-dessus de 7 000 Hz.',
        'low_pass_hz': 7000.0,
        'crest': 6.5,
        'sounds': grains('herbe', 0.200, [1.100, 1.400], [3.400, 3.680], 700,
                         ('le bruissement commence', 'elles bruissent, doucement', 'elles bruissent, fort')),
    }),
    {
        'tool': 'Magie : briques',
        'heard': 'des briques en plastique qu’on pose et qui s’emboîtent, une à une',
        'why': 'Dix bruits de briques en plastique d’un jeu de construction ; les quatre premiers servent : '
               'le premier quand la magie se pose, les autres tour à tour tant que le mur avance. Le '
               'troisième ne dure que 23 millièmes de seconde : du silence le prolonge. Adouci au-dessus de '
               '8 000 Hz.',
        'credit': '« Lego Bricks », enregistré par zq et publié sur OpenGameArt le 2 mai 2016',
        'credit_short': '« Lego Bricks » de zq (OpenGameArt)',
        'page': 'https://opengameart.org/content/lego-bricks',
        'url': 'https://opengameart.org/sites/default/files/bricks_3.zip',
        'original': 'bricks_3.zip',
        'sha256': 'f6718cadba01ae98b980b2120df2b0e3af25a9cf07dfbdbed1ad221a97cef53d',
        'licence': CC0,
        'low_pass_hz': 8000.0,
        'sounds': [
            {'key': 'briques', 'role': 'la première brique', 'member': 'bricks/Brick 01.wav',
             'member_sha256': '05fb186528ce88c42425c96089908f11968fc39e09ca68fbaf6bb484b318b0de',
             'segment': (0.000, 0.260), 'fade_in_ms': 3, 'fade_out_ms': 60, 'peak': 4500},
            {'key': 'briques1', 'role': 'une brique de plus', 'member': 'bricks/Brick 02.wav',
             'member_sha256': '8546ec81c5f93afaad1a04814ebce15908da13466baa67f00b8d8fcfa0d155d3',
             'segment': (0.000, 0.260), 'fade_in_ms': 3, 'fade_out_ms': 60, 'peak': 4500},
            {'key': 'briques2', 'role': 'une brique de plus', 'member': 'bricks/Brick 03.wav',
             'member_sha256': '040f2ba59824d49c1aa20811ff079791040761c9c923d4b132a714d6b2377450',
             'segment': (0.000, 0.035), 'pad': True, 'fade_in_ms': 3, 'fade_out_ms': 15, 'peak': 4500},
            {'key': 'briques3', 'role': 'une brique de plus', 'member': 'bricks/Brick 04.wav',
             'member_sha256': '10de8c027fe7d8930ec3d5068e181954ebd00fefe49916b5669a632bc732ddd3',
             'segment': (0.000, 0.2318), 'fade_in_ms': 3, 'fade_out_ms': 60, 'peak': 4500},
        ],
    },
    dict(sonotheque('papier-bulle-eclatements-s0462.html', 462, 'Papier bulle : éclatements', '0462.ogg',
                    'd93ea47b22c927b489b78f0abd4a9dd0fdf4f0b7f2978201d8835b7edf0353e7'), **{
        'tool': 'Magie : confettis',
        'heard': 'des bulles d’emballage qui éclatent une à une, comme de petits pétards de fête',
        'why': 'De grosses bulles de papier bulle qu’on fait éclater : un éclatement quand la magie se '
               'pose, puis les autres tour à tour tant que les confettis volent.',
        'sounds': [
            {'key': 'confettis', 'role': 'la première bulle', 'segment': (0.381, 0.509),
             'fade_in_ms': 3, 'fade_out_ms': 30, 'peak': 5000},
        ] + [
            {'key': 'confettis%d' % (index + 1), 'role': 'une bulle de plus', 'segment': segment,
             'fade_in_ms': 3, 'fade_out_ms': 30, 'peak': 5000}
            for index, segment in enumerate([(1.578, 1.677), (2.682, 2.782), (3.792, 3.917), (5.734, 5.879)])
        ],
    }),
    dict(sonotheque('bouchon-de-stylo-s0054.html', 54, 'Bouchon de stylo', '0054.ogg',
                    '382a84a575d4ca1817ac0eb679f127734ddbe4810140cec3671a8da0e78e0a28'), **{
        'tool': 'Choix d’un outil ou d’un bouton',
        'heard': 'le bouchon d’un stylo qu’on ouvre',
        'why': 'Le petit clic d’un bouchon de stylo, enregistré de près : on prend un outil. Adouci '
               'au-dessus de 8 000 Hz.',
        'low_pass_hz': 8000.0,
        'sounds': [{'key': 'outil', 'role': 'le bouchon s’ouvre', 'segment': (0.170, 0.420),
                    'fade_in_ms': 4, 'fade_out_ms': 60, 'peak': 4800}],
    }),
    dict(freesound('paespedro', 174718, 'WAV, 44,1 kHz, 32 bits, stéréo, 0,47 s'), **{
        'tool': 'Choix d’une couleur',
        'heard': 'une goutte d’eau qui tombe',
        'why': 'Une seule goutte d’eau, enregistrée de près : une goutte de peinture.',
        'credit': '« Single Water Drop », enregistré par paespedro (Freesound, son n° 174718), publié le '
                  '18 janvier 2013',
        'credit_short': '« Single Water Drop » de paespedro (Freesound)',
        'url': 'https://cdn.freesound.org/previews/174/174718_1850811-hq.ogg',
        'original': '174718_1850811-hq.ogg',
        'sha256': '236ce9ac3b8375b97aca1564caa7f54f6329f20aa789e17b9ed3bc2cfbeac8fa',
        'sounds': [{'key': 'couleur', 'role': 'la goutte', 'segment': (0.028, 0.278),
                    'fade_in_ms': 4, 'fade_out_ms': 60, 'peak': 4800}],
    }),
    dict(sonotheque('page-qui-tourne-s0164.html', 164, 'Page qui tourne', '0164.ogg',
                    'a449aafe22f7b9fbef01ef2e6c6209a3b4ca864ca82b7da8d38c341f0ce72f6e', author='DavidGreck'), **{
        'tool': 'Annuler',
        'heard': 'une page de livre qu’on tourne',
        'why': 'Une page qu’on tourne : on revient d’un pas en arrière.',
        'sounds': [{'key': 'annuler', 'role': 'la page tourne', 'segment': (0.000, 0.440),
                    'fade_in_ms': 4, 'fade_out_ms': 60, 'peak': 4800}],
    }),
    {
        'tool': 'Rétablir',
        'heard': 'une autre page de livre qu’on tourne',
        'why': 'Une page qu’on tourne, prise parmi dix pages de livre tournées : on refait le pas. Son '
               'auteur aime qu’on le cite, avec un lien vers sa page '
               '(https://opengameart.org/users/starninjas).',
        'credit': '« book_flip.5 », de « 10 Book Page Flips », enregistré par StarNinjas et publié sur '
                  'OpenGameArt le 8 mars 2021',
        'credit_short': '« book_flip.5 » de StarNinjas, opengameart.org/users/starninjas '
                        '(« 10 Book Page Flips », OpenGameArt)',
        'page': 'https://opengameart.org/content/10-book-page-flips',
        'url': 'https://opengameart.org/sites/default/files/book_flips_-_starninjas.zip',
        'original': 'book_flips_-_starninjas.zip',
        'sha256': '0ff49c3677ea0e64544aeda3a0aa2ce71ee5d42b266da9e54421252a5ca5f20f',
        'licence': CC0,
        'sounds': [{'key': 'retablir', 'role': 'la page tourne', 'member': 'book_flip.5.ogg',
                    'member_sha256': '3fd510b29e52ea6f47a87472707d1e159b09dfeada5ae9e25a3525071ecc2a6a',
                    'segment': (0.000, 0.700), 'fade_in_ms': 4, 'fade_out_ms': 60, 'peak': 4800}],
    },
    dict(sonotheque('manipulation-de-papier-s0785.html', 785, 'Manipulation de papier', '0785.ogg',
                    'edc24b53cddf34fb53ce23763bd91631d908cabc0645867b97cdf5425195ec7d'), **{
        'tool': 'Nouvelle feuille',
        'heard': 'une feuille de papier qu’on prend et qu’on pose',
        'why': 'Une petite feuille de papier qu’on manipule, enregistrée de près. Adouci au-dessus de '
               '10 000 Hz.',
        'low_pass_hz': 10000.0,
        'sounds': [{'key': 'feuille', 'role': 'la feuille', 'segment': (0.130, 0.910),
                    'fade_in_ms': 4, 'fade_out_ms': 60, 'peak': 4800}],
    }),
    dict(sonotheque('idee-2-s1399.html', 1399, 'Idée #2', '1399.flac',
                    'fe40a8703100e28c0831f7c07ad5075e8ed94f0eba9d9f35a7eeea9d5f63418e'), **{
        'tool': 'Enregistrer',
        'heard': 'la note sol d’un métallophone, qui sonne longtemps',
        'why': 'Le bruit d’une idée dans les dessins animés : la note sol d’un métallophone, celle d’une '
               'bonne réponse dans un jeu télévisé. Son tintement s’éteint en quatre dixièmes de seconde, '
               'pour tenir dans une seconde. Adouci au-dessus de 10 000 Hz.',
        'low_pass_hz': 10000.0,
        'sounds': [{'key': 'enregistre', 'role': 'la note', 'segment': (0.030, 1.030),
                    'fade_in_ms': 4, 'fade_out_ms': 400, 'peak': 4800}],
    }),
    dict(sonotheque('boing-cartoon-1-s2277.html', 2277, 'Boing cartoon #1', '2277.flac',
                    '9085dfe58a86fb460ba02639ef419287022b5eba690d8754a90489b90848452b'), **{
        'tool': 'Remarque : « ce n’est pas possible ici »',
        'heard': 'une guimbarde qui fait « boing »',
        'why': 'Une guimbarde qui imite un rebond de dessin animé : une remarque amusante, jamais une '
               'alarme.',
        'sounds': [{'key': 'oups', 'role': 'le rebond', 'segment': (0.120, 1.020),
                    'fade_in_ms': 4, 'fade_out_ms': 200, 'peak': 4800}],
    }),
    dict(sonotheque('projecteur-8mm-1-s2823.html', 2823, 'Projecteur 8mm, #1', '2823.flac',
                    '7424752d9c48fd435b83b7a84d2837af1d48aaeaa2ef5f7b7f4d3572e8fd71d4'), **{
        'tool': 'Film du dessin, quand il commence',
        'heard': 'le cliquetis d’un projecteur de films 8 mm',
        'why': 'Un projecteur de films 8 mm qui tourne, enregistré de près : on entend le film défiler. '
               'Il monte doucement et s’éteint en trois dixièmes de seconde. Adouci au-dessus de '
               '7 000 Hz.',
        'low_pass_hz': 7000.0,
        'sounds': [{'key': 'film', 'role': 'le projecteur tourne', 'segment': (0.000, 1.000),
                    'fade_in_ms': 30, 'fade_out_ms': 300, 'peak': 4800}],
    }),
    dict(sonotheque('applaudissements-25-50-pers-2-s0813.html', 813, 'Applaudissements 25-50 pers. #2',
                    '0813.ogg', 'c4abae66561d19780727b84a45c9fb41cc624c0c8b06d3484f32ce5015ae328c'), **{
        'tool': 'Film du dessin, quand il finit',
        'heard': 'des applaudissements',
        'why': 'Vingt-cinq à cinquante personnes qui applaudissent après un petit spectacle en plein air ; '
               'leurs applaudissements s’éteignent en trois dixièmes et demi de seconde.',
        'sounds': [{'key': 'bravo', 'role': 'on applaudit', 'segment': (0.030, 1.030),
                    'fade_in_ms': 4, 'fade_out_ms': 350, 'peak': 5100}],
    }),
    {
        'tool': 'Premier clic d’un geste en deux clics',
        'heard': 'un tout petit clic',
        'why': 'Un clic pris en entier dans les sons d’interface de Kenney ; il dure douze millièmes de '
               'seconde, et commence avec le fichier : trois millièmes de silence le précèdent, et du '
               'silence le suit.',
        'credit': '« click_002 », de « Interface Sounds », de Kenney, publié sur OpenGameArt le '
                  '26 février 2020',
        'credit_short': '« click_002 » de Kenney (« Interface Sounds », OpenGameArt)',
        'page': 'https://opengameart.org/content/interface-sounds',
        'url': 'https://opengameart.org/sites/default/files/kenney_interfaceSounds.zip',
        'original': 'kenney_interfaceSounds.zip',
        'sha256': 'f2193d072726d6758a5f7871b2dcc54dcce0d5c35c6f0a62f92549b327c81232',
        'licence': CC0,
        'sounds': [{'key': 'clic', 'role': 'le clic', 'member': 'Audio/click_002.ogg',
                    'member_sha256': 'adcd1f4adc35f1b41bc1b5bbefeff7aa44f2f3f0d96d3199b544140c7c1e761c',
                    'segment': (-0.003, 0.020), 'pad': True, 'fade_in_ms': 3, 'fade_out_ms': 10,
                    'peak': 4100}],
    },
    {
        'tool': 'Choisir',
        'heard': 'un petit clic, bref et sourd',
        'why': 'Un clic pris en entier dans le jeu de sons d’interface de Kenney.',
        'credit': '« click2 », du « UI SFX Set » (UI Audio) de Kenney Vleugels, Kenney.nl',
        'credit_short': '« click2 » de Kenney (UI Audio, Kenney.nl)',
        'page': 'https://kenney.nl/assets/ui-audio',
        'url': 'https://kenney.nl/media/pages/assets/ui-audio/490d233f68-1677590494/kenney_ui-audio.zip',
        'original': 'kenney_ui-audio.zip',
        'sha256': '946fc23a63d535d693eb31b2eabb80c8c28d6351e2186b344ceb71b2cb1d5eb6',
        'licence': CC0,
        'sounds': [{'key': 'choisir', 'role': 'le clic', 'member': 'Audio/click2.ogg',
                    'member_sha256': 'c394b46bc6737f7f7edfbfa3031ce621b7a43d498d456d6198364eee9cd3e306',
                    'segment': (0.000, 0.051), 'fade_in_ms': 3, 'fade_out_ms': 10, 'peak': 3800,
                    # Prepared on 8 October 2026 (Color 0.7.3), from the archive above.
                    'kept': '23fcb18607b921a779571e660b74bdd9f070c1e1c8d7945663987236c8e3b562'}],
    },
    dict(sonotheque('imprimante-jet-d-encre-s0169.html', 169, 'Imprimante jet d’encre', '0169.ogg',
                    '21d2d84ef0ed7475010f57f52598b115894d703668e9ae78419ecb8d5985f8a1'), **{
        'tool': 'Imprimer',
        'heard': 'une imprimante à jet d’encre qui imprime',
        'why': 'Une imprimante à jet d’encre qui imprime une page : le chariot qui file et le papier qui '
               'avance. Adouci au-dessus de 9 000 Hz.',
        'low_pass_hz': 9000.0,
        'sounds': [{'key': 'imprime', 'role': 'elle imprime', 'segment': (2.000, 3.000),
                    'fade_in_ms': 4, 'fade_out_ms': 250, 'peak': 4800}],
    }),
    dict(sonotheque('machine-a-ecrire-touche-s2842.html', 2842, 'Machine à écrire, touche', '2842.flac',
                    'eef2c09a89af32f3415cbab19608426c34534b1e4eba837cdc66af72fbadb809'), **{
        'tool': 'Texte, à chaque lettre',
        'heard': 'une touche de machine à écrire',
        'why': 'Une seule touche d’une machine à écrire « Hermes Precisa 305 », enregistrée de près : on '
               'l’entend à chaque lettre tapée. Adoucie au-dessus de 9 000 Hz.',
        'low_pass_hz': 9000.0,
        'sounds': [{'key': 'texte', 'role': 'une touche', 'segment': (0.090, 0.290),
                    'fade_in_ms': 4, 'fade_out_ms': 60, 'peak': 5000}],
    }),
    dict(sonotheque('machine-a-ecrire-espace-s2843.html', 2843, 'Machine à écrire, espace', '2843.flac',
                    'ccc16e0382b934b20c8d92a5d4ea2a505b0073b0b30e20b23e5522439f1fa772'), **{
        'tool': 'Texte, à chaque espace',
        'heard': 'la barre d’espace de la même machine à écrire',
        'why': 'La barre d’espace de la même « Hermes Precisa 305 », plus sourde qu’une lettre.',
        'sounds': [{'key': 'espace', 'role': 'la barre d’espace', 'segment': (0.050, 0.410),
                    'fade_in_ms': 4, 'fade_out_ms': 60, 'peak': 4800}],
    }),
    dict(sonotheque('machine-ecrire-cloche-s2844.html', 2844, 'Machine à écrire, cloche #1', '2844.flac',
                    'cec6fa5211458146506969b5c83de045f20be66fc07dd62c7b80796f1f2b192d'), **{
        'tool': 'Texte, quand il est posé',
        'heard': 'la sonnette de la même machine à écrire, en fin de ligne',
        'why': 'La sonnette de la même « Hermes Precisa 305 » : le texte est posé. Elle s’éteint en '
               'quatre dixièmes de seconde, pour tenir dans une seconde. Adoucie au-dessus de 9 000 Hz.',
        'low_pass_hz': 9000.0,
        'sounds': [{'key': 'sonnette', 'role': 'la sonnette', 'segment': (0.000, 1.000),
                    'fade_in_ms': 4, 'fade_out_ms': 400, 'peak': 4800}],
    }),
    dict(freesound('I.fekry', 470710, 'WAV, 44,1 kHz, 16 bits, stéréo, 1,6 s'), **{
        'tool': 'Tampon',
        'heard': 'un tampon encreur qu’on appuie sur le papier',
        'why': 'Un tampon traditionnel qu’on appuie d’un coup, enregistré de près : le coup, puis le '
               'tampon qui se relève.',
        'credit': '« traditional stamp.wav », enregistré par I.fekry (Freesound, son n° 470710), publié le '
                  '18 mai 2019',
        'credit_short': '« traditional stamp » de I.fekry (Freesound)',
        'url': 'https://cdn.freesound.org/previews/470/470710_9906084-hq.ogg',
        'original': '470710_9906084-hq.ogg',
        'sha256': 'd1a936c382b330cafbba94dc9e6886c9bdbc0343dbff7ad97be68938aafdc11a',
        'sounds': [{'key': 'tampon', 'role': 'le coup', 'segment': (0.452, 0.902),
                    'fade_in_ms': 4, 'fade_out_ms': 80, 'peak': 4800}],
    }),
    dict(freesound('13F_Panska_Koprivikova_Klara', 378317, 'WAV, 48 kHz, 16 bits, stéréo, 4,2 s'), **{
        'tool': 'Remplir',
        'heard': 'un seau d’eau qu’on vide, l’eau qui coule puis tombe à flots',
        'why': 'Le seau penche, un filet coule, puis le seau bascule et l’eau tombe à flots ; l’extrait '
               's’éteint pendant qu’elle coule encore. Adouci au-dessus de 6 000 Hz : les éclaboussures '
               'y sifflaient.',
        'credit': '« pouring bucket », enregistré par 13F_Panska_Koprivikova_Klara (Freesound, son '
                  'n° 378317), publié le 29 janvier 2017',
        'credit_short': '« pouring bucket » de 13F_Panska_Koprivikova_Klara (Freesound)',
        'url': 'https://cdn.freesound.org/previews/378/378317_7020096-hq.ogg',
        'original': '378317_7020096-hq.ogg',
        'sha256': '3d43aaa1d3fe669443b7952e9654b413350620c5a697d9406c30d19076980c3d',
        'low_pass_hz': 6000.0,
        'sounds': [{'key': 'pot', 'role': 'le seau se vide', 'segment': (0.700, 1.600),
                    'fade_in_ms': 8, 'fade_out_ms': 200, 'peak': 5000}],
    }),
]

# The recordings whose very nature is a click, and how far each may jump
# from one sample to the next, in tenths of its peak; the same list as in
# the tests of the core. None needs it at the moment.
CLICKS = {}


def fail(message):
    raise SystemExit('preparer-les-sons : ' + message)


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def original_bytes(folder, source, sound):
    """The bytes of the original, checked; for a member of an archive, the
    bytes of that member, checked as well. None for a kept sound whose
    original is absent."""
    path = Path(folder) / source['original']
    if not path.is_file():
        if sound.get('kept'):
            return None
        fail('original absent : %s (à télécharger depuis %s)' % (path, source['url']))
    data = path.read_bytes()
    if sha256(data) != source['sha256']:
        fail('%s n’est pas l’original attendu (SHA-256 %s au lieu de %s).'
             % (path, sha256(data), source['sha256']))
    member = sound.get('member')
    if member is None:
        return data
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        try:
            data = archive.read(member)
        except KeyError:
            fail('%s ne contient pas %s.' % (path, member))
    if sha256(data) != sound['member_sha256']:
        fail('%s de %s n’est pas le fichier attendu.' % (member, path))
    return data


def decode(data):
    """Rate, channels and the samples of the first audio stream, as floats
    at the rate of the original, the channels interleaved."""
    probe = subprocess.run(
        ['ffprobe', '-v', 'error', '-select_streams', 'a:0', '-show_entries',
         'stream=sample_rate,channels', '-of', 'json', '-i', 'pipe:0'],
        input=data, capture_output=True, check=True)
    stream = json.loads(probe.stdout.decode('utf-8'))['streams'][0]
    rate, channels = int(stream['sample_rate']), int(stream['channels'])
    raw = subprocess.run(
        ['ffmpeg', '-v', 'error', '-nostdin', '-i', 'pipe:0', '-map', '0:a:0',
         '-f', 'f64le', '-acodec', 'pcm_f64le', 'pipe:1'],
        input=data, capture_output=True, check=True).stdout
    samples = array('d')
    samples.frombytes(raw[:len(raw) // 8 * 8])
    if sys.byteorder != 'little':
        samples.byteswap()
    return rate, channels, samples


def total(values):
    """The sum, one addition after the other. Not sum(): since Python 3.12
    it compensates the rounding of each addition, which changes the last
    bits of the result from one version of Python to the next."""
    result = 0.0
    for value in values:
        result += value
    return result


def mono(samples, channels):
    if channels == 1:
        return list(samples)
    count = len(samples) // channels
    return [total(samples[index * channels:(index + 1) * channels]) / channels
            for index in range(count)]


def sine(turns):
    """sin(2π·turns). The turn is folded into the quarter around zero, where
    seven terms of the series are right to 1e-9."""
    if turns < 0:
        return -sine(-turns)
    turn = turns - int(turns)
    if turn < 0.25:
        folded = turn
    elif turn < 0.75:
        folded = 0.5 - turn
    else:
        folded = turn - 1.0
    angle = TAU * folded
    square = angle * angle
    series = 1.0
    k = 12.0
    while k >= 2.0:
        series = 1.0 - series * square / (k * (k + 1.0))
        k -= 2.0
    return angle * series


def cosine(turns):
    return sine(abs(turns) + 0.25)


def resample(samples, source_rate, first, count):
    """count samples at 44 100 Hz from the frame `first` on, interpolated
    with a sinc limited by a Blackman window, 32 lobes each side. Below the
    rate of the original the sinc is widened so that nothing folds back.
    Before the start and after the end of the original lies silence."""
    if source_rate == RATE:
        return [samples[index] if 0 <= index < len(samples) else 0.0
                for index in range(first, first + count)]
    narrow = min(1.0, RATE / source_rate)
    half = int(32 / narrow) + 1
    kernels = {}
    out = []
    for frame in range(first, first + count):
        position = frame * source_rate
        base, phase = divmod(position, RATE)
        kernel = kernels.get(phase)
        if kernel is None:
            offset = phase / RATE
            kernel = []
            for tap in range(-half + 1, half + 1):
                distance = offset - tap
                if distance == 0:
                    value = narrow
                else:
                    x = narrow * distance
                    # sin(πx)/(πx) times the width of the band.
                    value = narrow * sine(x / 2.0) / (TAU / 2.0 * x)
                edge = distance / half
                window = 0.42 + 0.5 * cosine(edge / 2.0) + 0.08 * cosine(edge)
                kernel.append(value * window if abs(edge) < 1.0 else 0.0)
            kernels[phase] = kernel
        mixed = 0.0
        for tap, weight in zip(range(-half + 1, half + 1), kernel):
            index = base + tap
            if 0 <= index < len(samples):
                mixed += samples[index] * weight
        out.append(mixed)
    return out


def biquad(samples, b0, b1, b2, a1, a2):
    """One second-order section, run forth then back: no shift in time,
    twice the slope."""
    def run(values):
        out = []
        x1 = x2 = y1 = y2 = 0.0
        for x in values:
            y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2, x1, y2, y1 = x1, x, y1, y
            out.append(y)
        return out

    return run(run(samples)[::-1])[::-1]


def high_pass(samples):
    """A Butterworth filter of the second order at HIGH_PASS_HZ."""
    turns = HIGH_PASS_HZ / (2.0 * RATE)
    k = sine(turns) / cosine(turns)
    root2 = 1.4142135623730951
    norm = 1.0 / (1.0 + root2 * k + k * k)
    return biquad(samples, norm, -2.0 * norm, norm, 2.0 * (k * k - 1.0) * norm,
                  (1.0 - root2 * k + k * k) * norm)


def low_pass(samples, hertz):
    """A Butterworth filter of the second order at `hertz`: it softens what
    hisses above it."""
    turns = hertz / (2.0 * RATE)
    k = sine(turns) / cosine(turns)
    root2 = 1.4142135623730951
    norm = 1.0 / (1.0 + root2 * k + k * k)
    b0 = k * k * norm
    return biquad(samples, b0, 2.0 * b0, b0, 2.0 * (k * k - 1.0) * norm,
                  (1.0 - root2 * k + k * k) * norm)


def ease(position, length):
    """From 0 to 1 while position goes from 0 to length, without a corner at
    either end."""
    if position >= length:
        return 1.0
    x = position / length
    return x * x * (3.0 - 2.0 * x)


def effective(values):
    """The effective value: the square root of the mean of the squares,
    which IEEE 754 rounds exactly."""
    return math.sqrt(total(value * value for value in values) / len(values))


def soften(part, crest):
    """The rare peaks that stand more than three quarters of `crest` times
    the effective value above silence are bent towards `crest` times it,
    along a curve without a corner: a grain then follows another without
    a crack, and is loud enough under the ceiling."""
    level = effective(part)
    knee = 0.75 * crest * level
    room = crest * level - knee
    out = []
    for value in part:
        size = abs(value)
        if size > knee:
            over = size - knee
            size = knee + over / (1.0 + over / room)
            value = size if value > 0 else -size
        out.append(value)
    return out


def prepare(source, sound, data):
    """The samples of the finished sound, 16-bit integers, and its peak."""
    source_rate, channels, samples = decode(data)
    samples = mono(samples, channels)
    start, end = sound['segment']
    first, last = round(start * RATE), round(end * RATE)
    key = sound['key']
    if not first < last or last - first > MAX_FRAMES:
        fail('%s : segment %s impossible.' % (key, sound['segment']))
    if (first < 0 or (len(samples) * RATE) // source_rate < last) and not sound.get('pad'):
        fail('%s : le segment dépasse l’original.' % key)
    # The filter is run over a margin around the segment, so that the
    # segment has none of the filter's own start in it.
    margin = RATE // 4
    around_first = max(0, first - margin) if first >= 0 else first - margin
    around = resample(samples, source_rate, around_first, last + margin // 4 - around_first)
    mean = total(around) / len(around)
    around = high_pass([value - mean for value in around])
    if source.get('low_pass_hz'):
        around = low_pass(around, source['low_pass_hz'])
    part = around[first - around_first:last - around_first]
    count = len(part)
    rise = sound['fade_in_ms'] * MS
    fall = sound['fade_out_ms'] * MS
    if rise < 3 * MS or fall < 10 * MS or rise + fall > count:
        fail('%s : fondus impossibles.' % key)
    for index in range(count):
        part[index] *= ease(index, rise) * ease(count - 1 - index, fall)
    if source.get('crest'):
        part = soften(part, source['crest'])
    # A sound that swings more to one side than to the other pushes the
    # loudspeaker without making a sound: the excess is taken back along an
    # arch flat at both ends.
    arch = []
    for index in range(count):
        x = index / (count - 1)
        bow = 4.0 * x * (1.0 - x)
        arch.append(bow * bow)
    excess = total(part) / total(arch)
    part = [value - excess * weight for value, weight in zip(part, arch)]
    loudest = max(abs(value) for value in part)
    if 'level' in sound:
        # The peak that puts the effective value at the level asked for.
        peak = int(loudest * sound['level'] / effective(part) + 0.5)
    else:
        peak = sound['peak']
    scale = peak / loudest
    out = []
    for value in part:
        scaled = value * scale
        rounded = int(scaled - 0.5) if scaled < 0 else int(scaled + 0.5)
        out.append(max(-peak, min(peak, rounded)))
    return out, peak


def measures(samples, sharp=STEP_TENTHS):
    """What the tests of the core check, and what they would say. `sharp`
    is the largest jump allowed between two neighbours, in tenths of the
    peak: ten for every sound, more for a recording made of clicks, which
    the tests of the core name one by one."""
    level = [abs(sample) for sample in samples]
    loudest = max(level)
    count = len(samples)
    energy = sum(sample * sample for sample in samples)
    steps = max(abs(b - a) for a, b in zip(samples, samples[1:]))
    steepness = sum((b - a) * (b - a) for a, b in zip(samples, samples[1:]))
    early = max(level[:MS // 2 + 1])
    half = next(index for index, value in enumerate(level) if value * 2 >= loudest)
    late = max(level[count - 2 * MS:])
    balance = sum(samples)
    # The loudest 20 ms, in integers: exact.
    width = min(LOUD_FRAMES, count)
    window = sum(sample * sample for sample in samples[:width])
    loud = window
    for index in range(width, count):
        window += samples[index] * samples[index] - samples[index - width] * samples[index - width]
        loud = max(loud, window)
    centre = math.asin(min(1.0, math.sqrt(steepness / energy) / 2.0)) * RATE / math.pi
    problems = []
    if not LEAST_PEAK <= loudest <= CEILING:
        problems.append('crête %d hors de %d à %d' % (loudest, LEAST_PEAK, CEILING))
    if samples[0] != 0 or samples[-1] != 0:
        problems.append('premier ou dernier échantillon non nul')
    if not LEAST_FRAMES <= count <= MAX_FRAMES:
        problems.append('%d échantillons' % count)
    if early * 5 > loudest:
        problems.append('départ trop brusque (%d dans la première demi-milliseconde)' % early)
    if half < MS:
        problems.append('moitié de la crête atteinte en %d échantillons' % half)
    if late * 50 > loudest:
        problems.append('fin trop forte (%d dans les 2 dernières ms)' % late)
    if steps * 10 > loudest * sharp:
        problems.append('saut de %d entre deux échantillons' % steps)
    if loud < LOUDEST_AT_LEAST * LOUDEST_AT_LEAST * width:
        problems.append('trop faible : %.0f au plus fort' % math.sqrt(loud / width))
    if loudest * loudest * width > SPIKE * SPIKE * loud:
        problems.append('une pointe seule : crête %d pour %.0f au plus fort'
                        % (loudest, math.sqrt(loud / width)))
    if not LOWEST_CENTRE <= centre <= HIGHEST_CENTRE:
        problems.append('énergie centrée sur %.0f Hz' % centre)
    if abs(balance) > count // 4:
        problems.append('somme des échantillons %d' % balance)
    return {'frames': count, 'peak': loudest, 'rms': math.sqrt(energy / count), 'step': steps,
            'sum': balance, 'loud': math.sqrt(loud / width), 'centre': centre}, problems


def wav_bytes(samples):
    data = b''.join(struct.pack('<h', sample) for sample in samples)
    return (b'RIFF' + struct.pack('<I', 36 + len(data)) + b'WAVEfmt '
            + struct.pack('<IHHIIHH', 16, 1, 1, RATE, RATE * 2, 2, 16)
            + b'data' + struct.pack('<I', len(data)) + data)


def samples_of(wav):
    """The samples of a WAV file written by wav_bytes."""
    data = array('h')
    data.frombytes(wav[44:])
    if sys.byteorder != 'little':
        data.byteswap()
    return list(data)


def seconds(value):
    return ('%.3f' % value).replace('.', ',')


def number(value):
    """A whole number as French writes it: 12 348, with a narrow space."""
    return '{:,}'.format(value).replace(',', ' ')


def decibels(peak):
    return ('%.1f' % (20 * math.log10(peak / 32768))).replace('.', ',').replace('-', '−')


def names(keys):
    quoted = ['« %s »' % key for key in keys]
    return quoted[0] if len(quoted) == 1 else ', '.join(quoted[:-1]) + ' et ' + quoted[-1]


def provenance(done):
    lines = [
        '# Provenance des sons enregistrés',
        '',
        'Écrit par [`scripts/sons/preparer-les-sons.py`](../../../../scripts/sons/preparer-les-sons.py) : '
        'ne pas modifier à la main. Les tests du cœur relisent ce fichier.',
        '',
        'Tous les sons du catalogue de `src/sound.rs` sont des enregistrements. Chacun est un court extrait '
        'd’un fichier publié sous **CC0** ou versé au **domaine public** par son auteur : aucune attribution '
        'n’est exigée, Color cite tout de même ses sources, ici et dans « À propos » → « Licences ». Aucun ne '
        'vient de Tux Paint ni d’EduPaint. Les originaux ne sont pas gardés dans le dépôt : chacun se '
        'retélécharge à l’adresse donnée et se reconnaît à son empreinte SHA-256. Pour un son de Freesound, '
        'le fichier utilisé est l’aperçu en Ogg Vorbis que le site publie pour tous : il ne donne l’original '
        'qu’à un compte connecté.',
        '',
        'Un outil qu’on promène sur la feuille — le pinceau, le feutre, la plume, la craie, l’aérographe, le '
        'crayon des formes, la gomme, l’arc-en-ciel, l’herbe — a cinq sons tirés du même enregistrement : le '
        'contact, quand il se pose, puis quatre « grains » qui se suivent tant que la main bouge, deux légers '
        'et deux appuyés, joués selon la vitesse de la main ou l’appui du stylet. Les briques et les '
        'confettis en ont quatre ou cinq, qu’on entend un par un. Ces grains sont mis au même niveau : la '
        'valeur efficace donnée (la racine de la moyenne des carrés des échantillons), celle des grains '
        'légers étant les trois quarts de celle des grains appuyés.',
        '',
        'Traitement commun, dans cet ordre : décodage par FFmpeg ; une seule voie, moyenne des voies de '
        'l’original ; passage à 44 100 Hz s’il le faut (sinus cardinal fenêtré par Blackman, 32 lobes de '
        'part et d’autre) ; retrait de la composante continue ; passe-haut de Butterworth d’ordre 2 à 60 Hz, '
        'appliqué dans les deux sens ; pour certains, un passe-bas du même ordre, appliqué de même, nommé '
        'plus bas ; extrait ; montée et descente en courbe « smoothstep », qui partent de zéro et y '
        'reviennent exactement ; pour certains, les rares pointes arrondies, nommé plus bas ; retrait, le '
        'long d’une arche nulle aux deux bouts, de ce qui pousserait le haut-parleur d’un côté (la somme des '
        'échantillons devient nulle) ; mise à l’échelle, à la crête ou à la valeur efficace donnée ; arrondi '
        'au plus proche sur 16 bits. Fichier : WAV PCM, mono, 16 bits, 44 100 Hz, en-tête de 44 octets. Pour '
        'refaire les fichiers : placer les originaux dans un dossier, puis '
        '`python3 -I scripts/sons/preparer-les-sons.py DOSSIER` (`--check` vérifie sans rien écrire).',
    ]
    for source, made in done:
        licence = source['licence']
        lines += [
            '',
            '## %s' % source['tool'],
            '',
            'Ce qu’on entend : %s. %s' % (source['heard'], source['why']),
            '',
            '- Enregistrement : %s' % source['credit'],
            '- Page : <%s>' % source['page'],
        ]
        if source.get('preview_of'):
            lines += [
                '- Fichier original : <%s> — %s ; Freesound ne le donne qu’à un compte connecté'
                % (source['page'], source['preview_of']),
                '- Fichier utilisé : <%s> — l’aperçu en Ogg Vorbis que Freesound publie pour tous'
                % source['url'],
                '- Licence : %s — <%s>' % (licence['name'], licence['url']),
                '- SHA-256 du fichier utilisé : `%s`' % source['sha256'],
            ]
        else:
            lines += [
                '- Fichier original : <%s>%s' % (source['url'], ' — une archive' if source['original'].endswith(
                    '.zip') else ''),
                '- Licence : %s — <%s>' % (licence['name'], licence['url']),
                '- SHA-256 de l’original : `%s`' % source['sha256'],
            ]
        if source.get('low_pass_hz'):
            lines.append('- Adouci : passe-bas de Butterworth d’ordre 2 à %s Hz, appliqué dans les deux sens'
                         % number(int(source['low_pass_hz'])))
        if source.get('crest'):
            crest = source['crest']
            lines.append('- Pointes arrondies : au-delà de %s fois la valeur efficace, elles se courbent vers '
                         '%s fois' % (('%g' % (0.75 * crest)).replace('.', ','), ('%g' % crest).replace('.', ',')))
        for sound, wav, facts in made:
            start, end = sound['segment']
            lines += ['', '### « %s » — %s' % (sound['key'], sound['role']), '']
            if sound.get('member'):
                lines.append('- Membre de l’archive : `%s`, SHA-256 `%s`' % (sound['member'], sound['member_sha256']))
            if start < 0:
                lines.append('- Extrait : de %s s à %s s du fichier, qui commence à 0 : du silence le précède'
                             % (seconds(start).replace('-', '−'), seconds(end)))
            else:
                lines.append('- Extrait : de %s s à %s s du fichier' % (seconds(start), seconds(end)))
            if 'level' in sound:
                lines.append('- Montée %d ms, descente %d ms ; valeur efficace %d, crête %d (%s dBFS)' % (
                    sound['fade_in_ms'], sound['fade_out_ms'], sound['level'], facts['peak'],
                    decibels(facts['peak'])))
            else:
                lines.append('- Montée %d ms, descente %d ms, crête %d (%s dBFS)' % (
                    sound['fade_in_ms'], sound['fade_out_ms'], facts['peak'], decibels(facts['peak'])))
            lines.append('- Fichier du cœur : `sons/%s.wav`, %d octets, %d échantillons (%s s)' % (
                sound['key'], len(wav), facts['frames'], seconds((facts['frames'] - 1) / RATE)))
            if facts.get('kept'):
                lines.append('- Gardé tel qu’il a été préparé le 8 octobre 2026 : le site de Kenney ne donne plus '
                             'son archive qu’à un navigateur ; le script le refait quand elle est dans le dossier')
            lines.append('- SHA-256 du fichier du cœur : `%s`' % sha256(wav))
    return '\n'.join(lines) + '\n'


def notices(done):
    """Entries of the page « Licences », as in the NOTICES file of Flutter:
    a name, an empty line, the notice. One entry per source."""
    entries = []
    for source, made in done:
        licence = source['licence']
        keys = [sound['key'] for sound, _, _ in made]
        entries.append(
            'Sons enregistrés\n\n'
            '%s %s (%s) : %s de %s\n'
            '%s\n'
            'Licence : %s — %s\n'
            'Aucune attribution n’est exigée ; Color cite ses sources.\n'
            % ('Son' if len(keys) == 1 else 'Sons', names(keys), source['tool'],
               'extrait' if len(keys) == 1 else 'extraits', source['credit_short'],
               source['page'], licence['name'], licence['url']))
    return ('\n' + RULE + '\n').join(entries)


def main(arguments):
    options = [argument for argument in arguments[1:] if argument.startswith('--')]
    folders = [argument for argument in arguments[1:] if not argument.startswith('--')]
    if len(folders) != 1 or set(options) - {'--check'}:
        print(__doc__)
        return 2
    keys = [sound['key'] for source in SOURCES for sound in source['sounds']]
    if len(set(keys)) != len(keys):
        fail('deux sons ont la même clé.')
    # Every original is checked before anything is computed.
    originals = [[original_bytes(folders[0], source, sound) for sound in source['sounds']]
                 for source in SOURCES]
    done = []
    for source, datas in zip(SOURCES, originals):
        made = []
        for sound, data in zip(source['sounds'], datas):
            key = sound['key']
            if data is None:
                path = OUTPUT / ('%s.wav' % key)
                wav = path.read_bytes() if path.is_file() else b''
                if sha256(wav) != sound['kept']:
                    fail('%s : ni l’original ni le fichier gardé.' % key)
                samples, peak = samples_of(wav), sound['peak']
            else:
                samples, peak = prepare(source, sound, data)
            facts, problems = measures(samples, CLICKS.get(key, STEP_TENTHS))
            facts['kept'] = data is None
            print('%-11s %6d échantillons, crête %5d, efficace %5.0f, au plus fort %5.0f, saut %5d, '
                  'centre %5.0f Hz, somme %+d%s'
                  % (key, facts['frames'], facts['peak'], facts['rms'], facts['loud'], facts['step'],
                     facts['centre'], facts['sum'], ' (gardé)' if data is None else ''))
            if facts['peak'] != peak:
                problems.append('crête %d au lieu de %d' % (facts['peak'], peak))
            if problems:
                fail('%s : %s.' % (key, ' ; '.join(problems)))
            made.append((sound, wav_bytes(samples), facts))
        done.append((source, made))
    files = {OUTPUT / ('%s.wav' % sound['key']): wav for _, made in done for sound, wav, _ in made}
    files[OUTPUT / 'PROVENANCE.md'] = provenance(done).encode('utf-8')
    files[OUTPUT / 'notices.txt'] = notices(done).encode('utf-8')
    stale_files = sorted(set(OUTPUT.glob('*.wav')) - set(files))
    if '--check' in options:
        stale = [path for path, data in files.items()
                 if not path.is_file() or path.read_bytes() != data]
        for path in stale:
            print('%s n’est pas ce que le script écrirait.' % path)
        for path in stale_files:
            print('%s n’est plus un son du cœur.' % path)
        if stale or stale_files:
            return 1
        print('%d sons : les fichiers de %s sont à jour.' % (len(files) - 2, OUTPUT))
        # And their packing without loss, which the cores of the stores
        # carry (Color 1.4).
        return pack_sounds(['--verifier'])
    OUTPUT.mkdir(exist_ok=True)
    for path, data in files.items():
        path.write_bytes(data)
        print('%s, %d octets' % (path, len(data)))
    for path in stale_files:
        path.unlink()
        print('%s retiré : il n’est plus un son du cœur' % path)
    return pack_sounds([])


def pack_sounds(arguments):
    """emballer-les-sons.py, beside this script: the sounds packed without
    loss for the cores of the stores (Color 1.4)."""
    packer = Path(__file__).resolve().with_name('emballer-les-sons.py')
    return subprocess.run([sys.executable, '-I', str(packer), *arguments]).returncode


if __name__ == '__main__':
    sys.exit(main(sys.argv))

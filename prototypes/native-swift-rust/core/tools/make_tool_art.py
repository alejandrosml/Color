#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Color 1.3 : les dessins des outils et de leurs pointeurs.

Décision du propriétaire (3 décembre 2026) : une teinte par outil, chaque
outil dessiné tel qu'il est, sans le contour sombre commun d'avant. Chaque
objet a deux ou trois tons de sa teinte : la teinte sert de repère en plus de
la forme, jamais seule. Les pointeurs gardent « la pointe » de la 1.2 (le
repère commun, en haut à gauche, au point (3, 3)), qui est la petite flèche
nord-ouest décidée pour les seuls pointeurs ; le pinceau, le pot et
« Choisir » y prennent les couleurs de leur nouveau bouton.

    make_tool_art.py [DOSSIER]

Écrit les SVG dans art/interface/ (ou DOSSIER) : chaque dessin est posé et
centré sur la grille de 64 unités d'après la boîte de ce qu'il peint
(rsvg-convert la mesure), le plus grand côté à 54 unités.

Auteur : Alejandro San Martin Lamas — https://github.com/alejandrosml
"""
import io
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / 'art' / 'interface'
SIDE = 54.0          # le plus grand côté d'un dessin, sur la grille de 64

# Les teintes : un outil, une famille de couleurs.
BLUE, BLUE_L, BLUE_D = '#2d7ff9', '#6aa8ff', '#1b4fa8'
GREEN, GREEN_L, GREEN_D, GREEN_H = '#2fbf8a', '#8fe6c4', '#0c6b45', '#e9fbf3'
ORANGE, ORANGE_L, ORANGE_D, YELLOW = '#f28c28', '#ffb066', '#d9541a', '#ffc145'
PURPLE, PURPLE_L = '#7a5cd6', '#a892f0'
RED, RED_D, RED_L, RED_INK = '#e2504c', '#b93633', '#ffb0ad', '#7c2523'
TEAL, TEAL_L, TEAL_D, PINK_PAINT = '#12a5a5', '#5fd0cf', '#0b6f70', '#ff5fa2'
PINK, PINK_L, ERASER_BLUE = '#f58fb0', '#ffd0de', '#3f7fe0'
SLATE, SLATE_L = '#44566c', '#e8eef5'
GOLD, INDIGO, VIOLET = '#ffb400', '#3b2f8f', '#8a5cf0'
STEEL, STEEL_D = '#c3ccd6', '#8f9ba8'


def graduations():
    marks = []
    for k in range(13):
        x = -24 + 4 * k
        tall = 8 if k % 5 == 0 else 4.4
        marks.append('<path d="M%s 1.2v%s"/>' % (('%.1f' % x).rstrip('0').rstrip('.'), tall))
    return ''.join(marks)


def star(cx, cy, r_out, r_in, rotation=-90):
    import math
    points = []
    for k in range(10):
        r = r_out if k % 2 == 0 else r_in
        a = math.radians(rotation + 36 * k)
        points.append('%.2f %.2f' % (cx + r * math.cos(a), cy + r * math.sin(a)))
    return 'M' + ' L'.join(points) + ' Z'


def sparkle(cx, cy, r):
    k = r * 0.28
    return ('M{0} {1} L{2} {3} L{4} {5} L{2} {6} L{0} {7} L{8} {6} L{9} {5} L{8} {3} Z'
            .format(*('%.2f' % v for v in (cx, cy - r, cx + k, cy - k, cx + r, cy, cy + k, cy + r, cx - k, cx - r))))


# nom du fichier : (titre, description, dessin dans son propre repère)
TOOLS = {
    'pinceau': ('Pinceau', 'un pinceau à manche bleu et virole d’acier, ses poils en haut à gauche', f'''
<g transform="rotate(-45)">
 <rect x="-4.6" y="5" width="9.2" height="27" rx="4.6" fill="{BLUE}"/>
 <rect x="-4.6" y="5" width="4" height="27" rx="2" fill="{BLUE_L}"/>
 <rect x="-6.4" y="-5" width="12.8" height="11" rx="1.6" fill="{STEEL}"/>
 <rect x="-6.4" y="-1" width="12.8" height="2.4" fill="{STEEL_D}"/>
 <path d="M-6.4 -5 C-8.6 -13 -3.4 -19 0 -27 C3.4 -19 8.6 -13 6.4 -5 Z" fill="{BLUE_D}"/>
 <path d="M-2.4 -8 C-3.4 -13 -1.4 -17 0 -21" fill="none" stroke="{BLUE_L}" stroke-width="2" stroke-linecap="round"/>
</g>'''),
    'ligne': ('Ligne', 'une règle d’écolier verte, ses graduations et son trou, et le trait tiré le long', f'''
<g transform="rotate(-45)">
 <path d="M-27 -10 H27" stroke="{GREEN_D}" stroke-width="5" stroke-linecap="round"/>
 <rect x="-29" y="-1" width="58" height="19" rx="2.6" fill="{GREEN}"/>
 <rect x="-29" y="-1" width="58" height="10.5" rx="2.6" fill="{GREEN_L}"/>
 <rect x="-29" y="6" width="58" height="3.5" fill="{GREEN_L}"/>
 <g stroke="{GREEN_D}" stroke-width="1.5" stroke-linecap="round">{graduations()}</g>
 <circle cx="23.5" cy="13" r="2.3" fill="{GREEN_H}"/>
</g>'''),
    'formes': ('Formes', 'un carré, un rond et un triangle, de trois orangés', f'''
<rect x="18" y="30" width="26" height="26" rx="4" fill="{ORANGE}"/>
<circle cx="46" cy="27" r="13" fill="{YELLOW}"/>
<path d="M46 36 L60 59 L32 59 Z" fill="{ORANGE_D}" stroke="{ORANGE_D}" stroke-width="3" stroke-linejoin="round"/>'''),
    'rectangle': ('Rectangle', 'un rectangle orange et ses deux coins, d’où l’on glisse', f'''
<rect x="6" y="12" width="44" height="32" rx="4" fill="{ORANGE}"/>
<rect x="6" y="12" width="44" height="9" rx="4" fill="{ORANGE_L}"/>
<rect x="6" y="17" width="44" height="4" fill="{ORANGE_L}"/>
<circle cx="6" cy="12" r="5.4" fill="{ORANGE_D}"/>
<circle cx="50" cy="44" r="5.4" fill="{ORANGE_D}"/>'''),
    'ovale': ('Ovale', 'un ovale jaune orangé entre ses deux clics, en biais', f'''
<ellipse cx="28" cy="28" rx="24" ry="16" fill="{YELLOW}"/>
<path d="M12 22 C17 15 27 13 34 13.6" fill="none" stroke="#ffe08a" stroke-width="4" stroke-linecap="round"/>
<circle cx="7" cy="14" r="4.6" fill="{ORANGE_D}"/>
<circle cx="49" cy="42" r="4.6" fill="{ORANGE_D}"/>'''),
    'aimant': ('Aimant', 'un aimant en fer à cheval, ses deux pôles d’acier, qui redresse une forme', f'''
<path d="M10 40 V24 A16 16 0 0 1 42 24 V40" fill="none" stroke="{ORANGE_D}" stroke-width="12"/>
<path d="M6.6 30 V24 A19.4 19.4 0 0 1 22 5" fill="none" stroke="#f07a3c" stroke-width="3.4" stroke-linecap="round"/>
<rect x="4" y="40" width="12" height="9" rx="1.6" fill="{STEEL}"/>
<rect x="36" y="40" width="12" height="9" rx="1.6" fill="{STEEL}"/>
<rect x="4" y="46" width="12" height="3" rx="1" fill="{STEEL_D}"/>
<rect x="36" y="46" width="12" height="3" rx="1" fill="{STEEL_D}"/>
<path d="M18 55 C22 58 30 58 34 55" fill="none" stroke="{ORANGE}" stroke-width="3" stroke-linecap="round"/>
<path d="M14 61 C20 65 32 65 38 61" fill="none" stroke="{ORANGE_L}" stroke-width="3" stroke-linecap="round"/>'''),
    'texte': ('Texte', 'une grande lettre A violette', f'''
<path fill-rule="evenodd" d="M19 58 L34.5 17 H43.5 L59 58 H49 L46.2 49.5 H31.8 L29 58 Z M34.6 41.5 H43.4 L39 28.5 Z" fill="{PURPLE}" stroke="{PURPLE}" stroke-width="2" stroke-linejoin="round"/>
<path d="M22 58 L36 21" stroke="{PURPLE_L}" stroke-width="2.4" stroke-linecap="round"/>'''),
    'tampon': ('Tampon', 'un tampon encreur rouge et sa trace en pointillé', f'''
<circle cx="40" cy="23" r="9.5" fill="{RED}"/>
<path d="M35 30 H45 L48 42 H32 Z" fill="{RED_D}"/>
<rect x="22" y="41" width="36" height="10" rx="3.4" fill="{RED}"/>
<rect x="24" y="50" width="32" height="3.6" rx="1.2" fill="{RED_INK}"/>
<path d="M27 59.5 H53" stroke="{RED}" stroke-width="2.6" stroke-linecap="round" stroke-dasharray="1 5.4"/>
<circle cx="37" cy="20" r="2.6" fill="{RED_L}"/>'''),
    'remplir': ('Remplir', 'un seau turquoise plein de peinture rose, une coulure sur le bord', f'''
<g transform="rotate(8 40 42)">
 <path d="M24 30 A16 15 0 0 1 56 30" fill="none" stroke="{STEEL_D}" stroke-width="3" stroke-linecap="round"/>
 <path d="M22 30 H58 L54 57 A3 3 0 0 1 51 59.6 H29 A3 3 0 0 1 26 57 Z" fill="{TEAL}"/>
 <path d="M22 30 H31 L33 59.6 H29 A3 3 0 0 1 26 57 Z" fill="{TEAL_L}"/>
 <ellipse cx="40" cy="30" rx="18" ry="5.6" fill="{TEAL_D}"/>
 <ellipse cx="40" cy="30.8" rx="14.6" ry="3.8" fill="{PINK_PAINT}"/>
 <path d="M47 33 C47 33 52.6 34 52.6 33 V42 A2.8 2.8 0 0 1 47 42 Z" fill="{PINK_PAINT}"/>
</g>'''),
    'gomme': ('Gomme', 'une gomme rose dans son manchon bleu, et ses miettes', f'''
<g transform="translate(40 37) rotate(-32)">
 <rect x="-23" y="-11" width="46" height="22" rx="5" fill="{PINK}"/>
 <path d="M-4 -11 H18 A5 5 0 0 1 23 -6 V6 A5 5 0 0 1 18 11 H-4 Z" fill="{ERASER_BLUE}"/>
 <path d="M3 -11 V11" stroke="#ffffff" stroke-width="3"/>
 <path d="M-18 -6.4 H-9" stroke="{PINK_L}" stroke-width="2.6" stroke-linecap="round"/>
</g>
<g fill="{PINK}"><rect x="15" y="56" width="5" height="3" rx="1.5"/><rect x="24" y="58" width="6" height="3" rx="1.5"/><rect x="34" y="56.6" width="4" height="3" rx="1.5"/></g>'''),
    'choisir': ('Choisir', 'un cadre pointillé à quatre poignées autour d’une étoile', f'''
<rect x="23" y="24" width="34" height="34" rx="3" fill="{SLATE_L}" stroke="{SLATE}" stroke-width="3" stroke-dasharray="5.4 4.2" stroke-linecap="round"/>
<path d="{star(40, 41.6, 10.6, 4.6)}" fill="{GOLD}"/>
<g fill="#ffffff" stroke="{SLATE}" stroke-width="2.4"><rect x="19.6" y="20.6" width="7" height="7" rx="1.4"/><rect x="53.4" y="20.6" width="7" height="7" rx="1.4"/><rect x="19.6" y="54.4" width="7" height="7" rx="1.4"/><rect x="53.4" y="54.4" width="7" height="7" rx="1.4"/></g>'''),
    'magie': ('Magie', 'une baguette magique indigo, une grande étoile dorée et deux étincelles', f'''
<path d="M36 38 L57 59" stroke="{INDIGO}" stroke-width="6.4" stroke-linecap="round"/>
<path d="M36 38 L41 43" stroke="#ffffff" stroke-width="6.4" stroke-linecap="butt"/>
<path d="{star(32, 30.4, 13.6, 6)}" fill="{GOLD}" stroke="{GOLD}" stroke-width="2.4" stroke-linejoin="round"/>
<path d="{sparkle(52, 22, 6)}" fill="{VIOLET}"/>
<path d="{sparkle(22, 54.6, 4.6)}" fill="{VIOLET}"/>'''),
}

HEADER = ('<?xml version="1.0" encoding="UTF-8"?>\n<!-- SPDX-License-Identifier: MIT -->\n'
          '<!-- Color : le bouton « %s » (Color 1.3), %s. Une teinte par outil, sans contour sombre. '
          'Dessin original, grille de 64 unités. Auteur : Alejandro San Martin Lamas — '
          'https://github.com/alejandrosml -->\n')


def drawn_box(body):
    """La boîte de ce que peint `body` (dans son repère), mesurée au pixel près sur un rendu."""
    from PIL import Image
    scale, off = 8.0, 80.0
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s %s %s %s">%s</svg>'
           % (320 * scale / 4, 320 * scale / 4, -off, -off, 160 + 2 * off - 80, 160 + 2 * off - 80, body))
    side = int(320 * scale / 4)
    png = subprocess.run(['rsvg-convert', '-w', str(side), '-h', str(side), '-f', 'png'],
                         input=svg.encode(), check=True, capture_output=True).stdout
    im = Image.open(io.BytesIO(png)).getchannel('A')
    box = im.point(lambda v: 255 if v > 8 else 0).getbbox()
    unit = (160 + 2 * off - 80) / side
    return (box[0] * unit - off, box[1] * unit - off, box[2] * unit - off, box[3] * unit - off)


def placed(body):
    x0, y0, x1, y1 = drawn_box(body)
    w, h = x1 - x0, y1 - y0
    k = SIDE / max(w, h)
    tx, ty = 32 - k * (x0 + w / 2), 32 - k * (y0 + h / 2)
    return '<g transform="translate(%.2f %.2f) scale(%.4f)">%s\n</g>' % (tx, ty, k, body)


def write_tools():
    for name, (title, what, body) in TOOLS.items():
        svg = (HEADER % (title, what) + '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">\n'
               '<title>%s</title>\n%s\n</svg>\n') % (title, placed(body))
        (OUT / (name + '.svg')).write_text(svg, encoding='utf-8')


POINTER_HEADER = ('<?xml version="1.0" encoding="UTF-8"?>\n<!-- SPDX-License-Identifier: MIT -->\n'
                  '<!-- Color : %s (Color 1.3, couleurs de son nouveau bouton). %s Dessin original, grille de 64 '
                  'unités. Auteur : Alejandro San Martin Lamas — https://github.com/alejandrosml -->\n')
INK = '#293d4b'


def write_pointers():
    brush = POINTER_HEADER % (
        'le pointeur du pinceau',
        'Les poils sont la pointe : le trait part de leur bout, en haut à gauche, au point (3, 3), et ils '
        'prennent la couleur choisie (groupe « couleur ») ; le manche bleu et la virole d’acier sont ceux du '
        'bouton.') + f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <title>Le pointeur du pinceau</title>
  <path d="M3 3 C13 4 21 8 26.6 15.4 L15.4 26.6 C8 21 4 13 3 3 Z" fill="#ffffff" stroke="#ffffff" stroke-width="6.4" stroke-linejoin="round"/>
  <path d="M30 21.6 L57.4 49 C62 54 54 62 49 57.4 L21.6 30 Z" fill="{BLUE}" stroke="{INK}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M34 29 L52.6 47.6" fill="none" stroke="{BLUE_L}" stroke-width="2.6" stroke-linecap="round"/>
  <path d="M26.6 15.4 L32.6 21.4 L21.4 32.6 L15.4 26.6 Z" fill="{STEEL}" stroke="{INK}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
  <g id="couleur">
    <path d="M3 3 C13 4 21 8 26.6 15.4 L15.4 26.6 C8 21 4 13 3 3 Z" fill="#ed8c88"/>
  </g>
  <path d="M3 3 C13 4 21 8 26.6 15.4 L15.4 26.6 C8 21 4 13 3 3 Z" fill="none" stroke="{INK}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M8 8 C12 9.4 16 12 18.6 15" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-opacity=".75"/>
</svg>
'''
    (OUT / 'pointeur-pinceau.svg').write_text(brush, encoding='utf-8')
    pot = POINTER_HEADER % (
        'le pointeur du pot de peinture',
        'Le seau turquoise du bouton verse vers sa pointe, en haut à gauche, au point (3, 3) : là où la peinture '
        'ira. La peinture qui coule et celle du seau prennent la couleur choisie (groupes « couleur » et '
        '« couleur-pot »).') + f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <title>Le pointeur du pot de peinture</title>
  <path d="M3 3 C12 4.4 24 12 33.6 23 L24.4 33 C14 24 5.4 13 3 3 Z" fill="#ffffff" stroke="#ffffff" stroke-width="6.4" stroke-linejoin="round"/>
  <g transform="translate(41 43) rotate(-50) scale(.84)">
    <path d="M -16 -14 A 16 17 0 0 1 16 -14" fill="none" stroke="{INK}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M -18 -13 L 18 -13 L 13 20 L -13 20 Z" fill="{TEAL}" stroke="{INK}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M -12 -4 L -10 14" fill="none" stroke="{TEAL_L}" stroke-width="3" stroke-linecap="round"/>
    <g id="couleur-pot">
      <ellipse cx="0" cy="-13" rx="18" ry="5.4" fill="{PINK_PAINT}"/>
    </g>
    <ellipse cx="0" cy="-13" rx="18" ry="5.4" fill="none" stroke="{INK}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
  </g>
  <g id="couleur">
    <path d="M3 3 C12 4.4 24 12 33.6 23 L24.4 33 C14 24 5.4 13 3 3 Z" fill="{PINK_PAINT}"/>
  </g>
  <path d="M3 3 C12 4.4 24 12 33.6 23 L24.4 33 C14 24 5.4 13 3 3 Z" fill="none" stroke="{INK}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M8.6 8 C13 10 18 14 22 18.4" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-opacity=".75"/>
</svg>
'''
    (OUT / 'pointeur-remplir.svg').write_text(pot, encoding='utf-8')


if __name__ == '__main__':
    write_tools()
    write_pointers()
    print('Douze boutons et deux pointeurs écrits dans', OUT)

# SPDX-License-Identifier: MIT
# Color : le fauteuil du compagnon debout, rendu plus réaliste (Color 1.3) — la grande roue motrice avant avec
# son pneu cranté, sa jante dorée à cinq branches et son moyeu boulonné ; la roulette arrière sur sa fourche
# pivotante ; le vérin qui lève le siège ; le dossier rembourré sur sa coque ; l'appui-tête creusé qui épouse
# l'arrière du crâne, sur sa tige coudée.
# Auteur : Alejandro San Martin Lamas — https://github.com/alejandrosml
#
# Le programme remplace, dans les trois fichiers du compagnon, les groupes « chair-back-and-headrest »,
# « motor-base » et « front-drive-wheel » ; le reste du dessin (le personnage, l'arc-en-ciel) ne bouge pas.
#
#   python3 make_companion_chair.py            réécrit les fichiers du dépôt
#   python3 make_companion_chair.py --out DIR  écrit les trois fichiers dans DIR (pour les regarder d'abord)
import math
import os
import re
import sys

from shapely.geometry import LineString

HERE = os.path.dirname(os.path.abspath(__file__))
CORE = os.path.dirname(HERE)
ART = os.path.normpath(os.path.join(CORE, '..', '..', 'art', 'logo'))
FILES = (
    os.path.join(ART, 'color-logo-07-debout.svg'),
    os.path.join(ART, 'color-logo-07-debout-serre.svg'),
    os.path.join(CORE, 'art', 'interface', 'mascotte.svg'),
)

INK = '#293d4b'          # le trait
BODY = '#30363c'         # le fauteuil
DARK = '#262c32'         # les pneus
DEEP = '#20262b'         # le creux des jantes, la coque
SHEEN = '#4b5560'        # les reflets du fauteuil
SIDE = '#3e4852'         # le flanc des pneus
GOLD = '#d5b64b'
GOLD_LIGHT = '#efd686'
GOLD_DARK = '#a98a2c'
CHROME = '#cfd6dc'
CORAL = '#ed8c88'

# La tête du compagnon, dans les unités du fauteuil : le centre du visage et le bord du trait.
HEAD = (318.0, 116.0)


def f(v):
    s = ('%.2f' % v).rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def pt(p):
    return '%s %s' % (f(p[0]), f(p[1]))


def polar(c, r, deg):
    a = math.radians(deg)
    return (c[0] + r * math.cos(a), c[1] + r * math.sin(a))


def path_of(points, close=True):
    d = 'M' + ' L'.join(pt(p) for p in points)
    return d + (' Z' if close else '')


def polygon_path(poly):
    if poly.geom_type == 'MultiPolygon':
        poly = max(poly.geoms, key=lambda g: g.area)
    return path_of(list(poly.exterior.coords)[:-1])


def outlined(d, fill, width=7, ink=INK):
    return ('<path d="%s" fill="%s" stroke="%s" stroke-width="%s" stroke-linecap="round" '
            'stroke-linejoin="round"/>' % (d, fill, ink, f(width)))


def tube(points, width, fill, ink=INK, outline=None):
    d = path_of(points, close=False)
    edge = outline if outline is not None else width + 12
    return ('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>\n'
            '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>'
            % (d, ink, f(edge), d, fill, f(width)))


def line(points, colour, width, opacity=None):
    extra = ' opacity="%s"' % f(opacity) if opacity is not None else ''
    return ('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" '
            'stroke-linejoin="round"%s/>' % (path_of(points, close=False), colour, f(width), extra))


def arc(c, r, a0, a1, colour, width, opacity=None):
    n = max(8, int(abs(a1 - a0) / 3))
    return line([polar(c, r, a0 + (a1 - a0) * i / n) for i in range(n + 1)], colour, width, opacity)


def circle(c, r, fill, stroke=None, width=None):
    s = '' if stroke is None else ' stroke="%s" stroke-width="%s"' % (stroke, f(width))
    return '<circle cx="%s" cy="%s" r="%s" fill="%s"%s/>' % (f(c[0]), f(c[1]), f(r), fill, s)


def treaded(c, r, blocks, depth, offset=0.0):
    """The silhouette of a tyre seen from the side: a circle whose edge carries the blocks of the tread."""
    points = []
    step = 360.0 / blocks
    for k in range(blocks):
        a = offset + k * step
        for t, rr in ((0.0, r), (0.12, r + depth), (0.62, r + depth), (0.74, r)):
            points.append(polar(c, rr, a + t * step))
    return path_of(points)


def spoke(c, deg, r0, r1, w0, w1):
    """A spoke of the rim, wider where it meets the rim."""
    a = math.radians(deg)
    u = (math.cos(a), math.sin(a))
    n = (-u[1], u[0])
    p0 = (c[0] + u[0] * r0, c[1] + u[1] * r0)
    p1 = (c[0] + u[0] * r1, c[1] + u[1] * r1)
    return path_of([
        (p0[0] + n[0] * w0 / 2, p0[1] + n[1] * w0 / 2),
        (p1[0] + n[0] * w1 / 2, p1[1] + n[1] * w1 / 2),
        (p1[0] - n[0] * w1 / 2, p1[1] - n[1] * w1 / 2),
        (p0[0] - n[0] * w0 / 2, p0[1] - n[1] * w0 / 2),
    ])


def drive_wheel():
    c, r = (262.0, 410.0), 58.0
    out = ['<g id="front-drive-wheel">']
    # The tyre: its blocks on the edge, its sidewall, the shine of the rubber.
    out.append(outlined(treaded(c, r - 1.2, 40, 2.2, offset=4), DARK, 7))
    out.append(circle(c, 49.6, 'none', SIDE, 2.4))
    out.append(arc(c, 53.2, 198, 252, SHEEN, 3.2))
    out.append(arc(c, 53.2, 18, 40, SHEEN, 2.4, opacity=0.7))
    # The rim: its gold lip, its hollow, five spokes.
    out.append(circle(c, 39.2, DEEP, GOLD, 6.4))
    out.append(circle(c, 35.4, 'none', GOLD_DARK, 1.6))
    for k in range(5):
        out.append(outlined(spoke(c, -62 + 72 * k, 10, 35.5, 7.4, 11.5), GOLD, 2.4))
    out.append(arc(c, 39.2, 202, 246, GOLD_LIGHT, 2.4))
    # The hub: its cap and its five bolts.
    out.append(circle(c, 12.6, GOLD, INK, 3.4))
    for k in range(5):
        out.append(circle(polar(c, 7.4, -26 + 72 * k), 1.6, GOLD_DARK))
    out.append(circle(c, 3.6, DEEP))
    out.append('</g>')
    return '\n'.join(out)


def caster(c, r, stem):
    """A swivelling caster: its small treaded tyre, its rim, the fork that holds it under its stem."""
    out = []
    out.append(outlined(treaded(c, r - 0.8, 26, 1.6, offset=3), DARK, 6))
    out.append(circle(c, 22.4, 'none', SIDE, 1.6))
    out.append(arc(c, 25.0, 200, 248, SHEEN, 2.4))
    out.append(circle(c, 16.6, DEEP, GOLD, 4.2))
    out.append(arc(c, 16.6, 204, 246, GOLD_LIGHT, 1.7))
    # The fork leg on our side, from the stem down to the axle: it hides the middle of the wheel.
    out.append(tube([stem, ((stem[0] + c[0]) / 2 + 1.5, (stem[1] + c[1]) / 2 + 1.0), c], 9.5, BODY, outline=16.5))
    out.append(circle(c, 5.2, GOLD, INK, 2.6))
    out.append(circle(c, 1.8, DEEP))
    return out


def motor_base():
    out = ['<g id="motor-base">']
    # The actuator that lifts the seat to stand: its body, then its chrome rod.
    out.append(tube([(222, 386), (248, 366)], 6.4, CHROME, outline=14))
    out.append(tube([(248, 366), (286, 336)], 15, DEEP, outline=27))
    out.append(line([(256, 356), (278, 339)], SHEEN, 3.2))
    # The body of the base, its gold cover, the red reflector at the back.
    out.append(outlined('M160 378 H270 Q288 378 292 394 L294 420 Q294 432 282 432 H164 Q144 432 142 412 '
                        'L142 396 Q142 378 160 378 Z', BODY))
    out.append(outlined('M170 388 L236 386 Q246 386 243 396 L234 420 H180 Q166 420 167 408 Z', GOLD, 5.6))
    out.append(line([(180, 396), (228, 395)], GOLD_LIGHT, 4))
    out.append(outlined('M146.5 390 h6 v13 h-6 Z', CORAL, 2.6))
    # The rear caster: its stem under the back of the base, its fork trailing behind.
    out.append(outlined('M127 394 h15 v20 Q142 418 138 418 h-7 Q127 418 127 414 Z', BODY, 5.6))
    out.append(line([(131, 399), (131, 412)], SHEEN, 3))
    out.extend(caster((112.0, 440.0), 28.0, (134.5, 414.0)))
    # The small wheel in front, under the footplate, and the footplate itself.
    out.append(tube([(300, 424), (338, 448)], 8, BODY, outline=17.8))
    out.append(circle((340, 455), 11, DARK, INK, 5.6))
    out.append(circle((340, 455), 6.2, 'none', GOLD, 2.2))
    out.append(circle((340, 455), 2.6, GOLD))
    out.append(tube([(302, 392), (312, 442)], 10, BODY, outline=24))
    out.append(outlined('M306 438 H382 Q388 438 388 444 Q388 450 382 450 H306 Q300 450 300 444 Q300 438 306 438 Z',
                        BODY))
    out.append('</g>')
    return '\n'.join(out)


def headrest_pad():
    """The pad of the headrest: a thick band bent around the back of the skull, from the nape to above the ear,
    with rounded ends. Its inner edge runs just under the outline of the head, which covers it: the pad hugs
    the skull."""
    centre_r, half = 73.5, 11.5
    a0, a1 = 133.0, 193.0
    middle = LineString([polar(HEAD, centre_r, a0 + (a1 - a0) * i / 48) for i in range(49)])
    return middle.buffer(half, cap_style=1, join_style=1, quad_segs=12)


def chair_back():
    out = ['<g id="chair-back-and-headrest">']
    # The bent post behind the back that holds the headrest, and its clamp.
    out.append(tube([(257, 214), (251, 192), (243, 170), (239.5, 150)], 6.6, BODY, outline=14))
    out.append(outlined('M242.5 178 l11 -3.4 l3.6 11.4 l-11 3.4 Z', BODY, 4.2))
    # The headrest, hollowed to the skull; the head lies in its hollow.
    out.append(outlined(polygon_path(headrest_pad()), BODY, 7))
    out.append(arc(HEAD, 76.5, 147, 185, SHEEN, 3.6))
    out.append(arc(HEAD, 82.0, 143, 187, '#3a424a', 2.2))
    out.append(circle((238.5, 150.5), 5.6, BODY, INK, 4))
    # The shell of the back, then its cushion, shaped to the back of the child.
    shell = 'M254 204 Q253 194 261 192 L263 192 L270 300 Q270 306 264 306 L262 306 Q258 306 258 300 Z'
    out.append(outlined(shell, DEEP, 6))
    cushion = ('M262 300 Q258 254 259.5 204 Q260 190 274 189 L280 189 Q291 190 291.5 202 '
               'Q292 252 296 300 Q296.5 306 290 306 L268 306 Q262.5 306 262 300 Z')
    out.append(outlined(cushion, BODY, 7))
    out.append(line([(268, 202), (267.5, 252), (271, 294)], SHEEN, 4.4))
    # The seat, upright while he stands, behind his thighs.
    out.append(outlined('M266 300 L296 296 L312 386 Q313 396 302 397 L296 398 Q286 398 284 388 Z', BODY))
    out.append(line([(277, 312), (291, 382)], SHEEN, 3.6, opacity=0.85))
    out.append('</g>')
    return '\n'.join(out)


GROUPS = {
    'chair-back-and-headrest': chair_back,
    'motor-base': motor_base,
    'front-drive-wheel': drive_wheel,
}


def group_span(svg, name):
    start = svg.index('<g id="%s">' % name)
    depth = 0
    for tag in re.finditer(r'<g\b|</g>', svg[start:]):
        depth += 1 if tag.group() != '</g>' else -1
        if depth == 0:
            return start, start + tag.end()
    raise ValueError(name)


DESC_OLD = 'à grande roue motrice avant.'
DESC_NEW = ('à grande roue motrice avant, pneu cranté et jante à cinq branches, roulette arrière sur sa fourche '
            'pivotante, dossier rembourré et appui-tête creusé qui épouse l’arrière du crâne.')
NOTE_OLD = 'le fauteuil et l’arc-en-ciel de la 1.2.'
NOTE_NEW = ('l’arc-en-ciel de la 1.2 ; le fauteuil rendu plus réaliste (roues, dossier, appui-tête qui épouse '
            'le crâne : core/tools/make_companion_chair.py).')


def rewrite(svg):
    for name, make in GROUPS.items():
        a, b = group_span(svg, name)
        svg = svg[:a] + make() + svg[b:]
    svg = svg.replace(DESC_OLD, DESC_NEW, 1)
    svg = svg.replace(NOTE_OLD, NOTE_NEW, 1)
    return svg


def main(argv):
    out_dir = None
    if len(argv) >= 2 and argv[0] == '--out':
        out_dir = argv[1]
        os.makedirs(out_dir, exist_ok=True)
    for path in FILES:
        with open(path, encoding='utf-8') as source:
            svg = source.read()
        new = rewrite(svg)
        target = os.path.join(out_dir, os.path.basename(path)) if out_dir else path
        with open(target, 'w', encoding='utf-8') as sink:
            sink.write(new)
        print(target)


if __name__ == '__main__':
    main(sys.argv[1:])

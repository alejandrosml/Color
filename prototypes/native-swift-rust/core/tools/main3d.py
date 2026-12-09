# SPDX-License-Identifier: MIT
# Color : la main droite du compagnon posée sur la commande du fauteuil, avec de vrais doigts.
# Auteur : Alejandro San Martin Lamas — https://github.com/alejandrosml
#
# La main est construite en volume (X vers l'avant, Y vers le haut, Z vers le spectateur), puis projetée en
# perspective cavalière : l'avant de la main reste à sa longueur, la profondeur glisse un peu vers la droite.
# La paume repose sur le pommeau ; les quatre doigts s'enroulent devant lui. On les dessine du plus loin (l'index)
# au plus près (l'auriculaire) : ils se recouvrent naturellement, avec un fin pli entre deux doigts.
# Le pouce est replié de l'autre côté du pommeau, donc caché.
import math
from shapely.geometry import Polygon, Point, LineString, MultiLineString, MultiPolygon, GeometryCollection
from shapely.ops import unary_union
from formes import *  # noqa: F401,F403 (outils de dessin : formes.py, à côté)


def projector(origin, turn, kz=0.55, ky=0.10, scale=1.0):
    def P(p):
        X, Y, Z = p
        sx = (X - Z * kz) * scale
        sy = (-Y + Z * ky) * scale
        return add(origin, rot((sx, sy), turn)), Z + 0.15 * X
    return P


def chain(base, lengths, flex, splay):
    pts = [base]; acc = 0.0; s = math.radians(splay)
    for L, th in zip(lengths, flex):
        acc += th
        t = math.radians(acc)
        dx, dy = L * math.cos(t), -L * math.sin(t)
        x, y, z = pts[-1]
        pts.append((x + dx * math.cos(s), y + dy, z + dx * math.sin(s)))
    return pts


def quad_poly(p0, p1, h0, h1):
    n = perp(unit(sub(p1, p0)))
    return Polygon([add(p0, mul(n, h0)), add(p1, mul(n, h1)), sub(p1, mul(n, h1)), sub(p0, mul(n, h0))])


def capsule_poly(pts, radii):
    g = [Point(p).buffer(r, 12) for p, r in zip(pts, radii)]
    g += [quad_poly(pts[i], pts[i + 1], radii[i], radii[i + 1]) for i in range(len(pts) - 1)
          if math.hypot(*sub(pts[i + 1], pts[i])) > 1e-6]
    return unary_union(g)


def poly_d(g):
    """Polygone(s) shapely → chemin SVG."""
    if g.is_empty: return ''
    polys = [g] if isinstance(g, Polygon) else [p for p in getattr(g, 'geoms', []) if isinstance(p, Polygon)]
    d = ''
    for p in polys:
        for ring in [p.exterior] + list(p.interiors):
            cs = list(ring.coords)
            d += 'M' + ' L'.join(pt(c) for c in cs[:-1]) + ' Z '
    return d.strip()


def lines_d(g, minlen=0.6):
    if g.is_empty: return ''
    parts = []
    def walk(x):
        if isinstance(x, LineString): parts.append(x)
        elif hasattr(x, 'geoms'):
            for y in x.geoms: walk(y)
    walk(g)
    from shapely.ops import linemerge
    merged = linemerge([p for p in parts if p.length > 0]) if parts else None
    if merged is None: return ''
    segs = [merged] if isinstance(merged, LineString) else list(merged.geoms)
    return ' '.join('M' + ' L'.join(pt(c) for c in s.coords) for s in segs if s.length >= minlen)


FINGERS = [
    # nom, jointure (X, Y, Z), phalanges, flexions, rayons (jointure, milieu, bout, pointe), écart (degrés)
    ('index',       (16.8, 2.6, -6.6), (8.0, 5.2, 4.2),  (28, 55, 25), (3.7, 3.55, 3.35, 3.15), -2),
    ('majeur',      (17.5, 3.0, -2.2), (8.8, 5.8, 4.5),  (26, 55, 25), (3.8, 3.65, 3.45, 3.25), 0),
    ('annulaire',   (17.0, 2.7, 2.0),  (8.4, 5.4, 4.3),  (28, 55, 25), (3.7, 3.55, 3.35, 3.15), 1),
    ('auriculaire', (15.9, 1.9, 4.9),  (6.8, 4.4, 3.8),  (31, 53, 25), (3.35, 3.2, 3.05, 2.9), 1),
]


def build(origin, turn, fingers=FINGERS, wrist_r=7.2, kz=0.55, ky=0.10, scale=1.0, palm_drop=0.0, palm_x=10.0, palm_r=8.0):
    P = projector(origin, turn, kz, ky, scale)
    # la paume : enveloppe convexe du poignet, du milieu de la main et des jointures
    pts = []
    for k in range(24):
        t = 2 * math.pi * k / 24
        pts.append(P((0.0, wrist_r * math.sin(t), wrist_r * 0.9 * math.cos(t)))[0])
        pts.append(P((palm_x, 0.6 + palm_r * math.sin(t) - (palm_drop if math.sin(t) < 0 else 0), (palm_r + 0.8) * math.cos(t)))[0])
    for name, base, lengths, flex, radii, splay in fingers:
        for k in range(24):
            t = 2 * math.pi * k / 24
            pts.append(P((base[0] - 0.8, base[1] + radii[0] * 1.08 * math.sin(t), base[2] + radii[0] * math.cos(t)))[0])
    palm = Polygon(pts).convex_hull
    fl = []
    for fdef in fingers:
        name, base, lengths, flex, radii, splay = fdef
        p3 = chain(base, lengths, flex, splay)
        p2 = [P(p)[0] for p in p3]
        depth = sum(P(p)[1] for p in p3) / 4.0
        rr = [r * scale for r in radii]
        fl.append(dict(name=name, p3=p3, p2=p2, r=rr, depth=depth, poly=capsule_poly(p2, rr)))
    fl.sort(key=lambda d: d['depth'])
    return dict(palm=palm, fingers=fl, P=P)


def render(h, ink=6.0, extra=(), nails=True, crease_w=2.3, palm_creases=(), zone=0.55, nail_side=-0.34, nail_at=0.66):
    fl = h['fingers']
    hand = unary_union([h['palm']] + [g['poly'] for g in fl]).simplify(0.03)
    allshapes = list(extra) + [('<path d="%s"' % poly_d(hand), ink)]
    out = [union(allshapes, SKIN)]
    lines = []
    for i, g in enumerate(fl):
        if i == 0: continue
        farther = unary_union([x['poly'] for x in fl[:i]])
        nearer = unary_union([x['poly'] for x in fl[i + 1:]]) if i + 1 < len(fl) else None
        # le pli ne court que sur la partie qui retombe : de la moitié de la première phalange jusqu'au bout
        p2, rr = g['p2'], g['r']
        if zone <= 1.0:
            front = capsule_poly([add(p2[0], mul(sub(p2[1], p2[0]), zone)), p2[1], p2[2], p2[3]], [rr[1] + 1.5, rr[1] + 1.5, rr[2] + 1.5, rr[3] + 1.5])
        else:                                   # zone > 1 : on part de la deuxième phalange (zone - 1 de sa longueur)
            st = add(p2[1], mul(sub(p2[2], p2[1]), zone - 1.0))
            front = capsule_poly([st, p2[2], p2[3]], [rr[2] + 1.5, rr[2] + 1.5, rr[3] + 1.5])
            front = front.difference(Point(p2[1]).buffer(rr[1] + 0.2))
        ln = g['poly'].boundary.intersection(farther.buffer(-0.05)).intersection(front)
        if nearer is not None: ln = ln.difference(nearer.buffer(0.3))
        # pas de pli sur le dos de la main : on garde ce qui dépasse de la paume
        ln = ln.difference(h['palm'].buffer(-0.4))
        lines.append(lines_d(ln))
    out.append('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>' % (
        ' '.join(l for l in lines if l), CREASE, f(crease_w)))
    if nails:
        for i, g in enumerate(fl):
            a, b = g['p2'][2], g['p2'][3]
            d = unit(sub(b, a)); n = perp(d)
            r = g['r'][3]
            c = add(add(a, mul(sub(b, a), nail_at)), mul(n, nail_side * r))
            ang = math.degrees(math.atan2(d[1], d[0]))
            e = Point(0, 0).buffer(1.0, 32)
            from shapely import affinity
            e = affinity.scale(e, r * 0.7, r * 0.48)
            e = affinity.rotate(e, ang, origin=(0, 0))
            e = affinity.translate(e, c[0], c[1])
            e = e.intersection(g['poly'].buffer(-0.6))
            if i + 1 < len(fl):
                e = e.difference(unary_union([x['poly'] for x in fl[i + 1:]]).buffer(0.9))
            dd = poly_d(e)
            if dd: out.append('<path d="%s" fill="%s"/>' % (dd, NAIL))
    for d in palm_creases:
        out.append(crease(d, 2.2))
    return '\n'.join(out), hand

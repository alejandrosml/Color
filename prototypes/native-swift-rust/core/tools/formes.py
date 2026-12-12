# SPDX-License-Identifier: MIT
# Mascotte de face, reconstruite : épaules, coudes, mains, genoux et oreilles redessinés.
# Repart de logo.svg pour le visage, le crayon et le fauteuil ; le corps est recalculé ici.
import math, re, sys


INK, SKIN, TEAL, CREASE, NAIL = '#293d4b', '#f4cdb4', '#43ac9c', '#c98866', '#fbe7db'
EARIN = '#e3aa8c'
S7 = 'stroke="%s" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"' % INK


def add(a, b): return (a[0] + b[0], a[1] + b[1])
def sub(a, b): return (a[0] - b[0], a[1] - b[1])
def mul(a, k): return (a[0] * k, a[1] * k)
def unit(a):
    n = math.hypot(*a); return (a[0] / n, a[1] / n)
def perp(a): return (-a[1], a[0])
def rot(a, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (a[0] * c - a[1] * s, a[0] * s + a[1] * c)
def f(x): return ('%.2f' % x).rstrip('0').rstrip('.')
def pt(p): return f(p[0]) + ' ' + f(p[1])


def quad(p0, p1, h0, h1, tr=''):
    """Un tronçon de membre : de p0 (demi-largeur h0) à p1 (demi-largeur h1), bouts droits."""
    n = perp(unit(sub(p1, p0)))
    a, b, c, d = add(p0, mul(n, h0)), add(p1, mul(n, h1)), sub(p1, mul(n, h1)), sub(p0, mul(n, h0))
    return '<path%s d="M%s L%s L%s L%s Z"' % (tr, pt(a), pt(b), pt(c), pt(d))
def disc(c, r, tr=''): return '<circle%s cx="%s" cy="%s" r="%s"' % (tr, f(c[0]), f(c[1]), f(r))
def shape(d, tr=''): return '<path%s d="%s"' % (tr, d)


def union(shapes, color):
    """Plusieurs formes, un seul contour : tous les contours d'abord, puis tous les aplats."""
    out = [s + ' fill="%s" stroke="%s" stroke-width="%s" stroke-linejoin="round"/>' % (INK, INK, f(2 * w)) for s, w in shapes]
    out += [s + ' fill="%s"/>' % color for s, w in shapes]
    return '\n'.join(out)


def crease(d, w=2.4, tr=''):
    return '<path%s d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>' % (tr, d, CREASE, f(w))


def capsule(b, rb, t, rt):
    """Un doigt effilé : de la base b (rayon rb) au bout t (rayon rt)."""
    n = perp(unit(sub(t, b)))
    return 'M%s L%s A%s %s 0 0 0 %s L%s A%s %s 0 0 0 %s Z' % (
        pt(add(b, mul(n, rb))), pt(add(t, mul(n, rt))), f(rt), f(rt), pt(sub(t, mul(n, rt))),
        pt(sub(b, mul(n, rb))), f(rb), f(rb), pt(add(b, mul(n, rb))))



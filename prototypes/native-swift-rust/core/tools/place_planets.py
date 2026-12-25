#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Puts the planets of tools/planets-decor.json (make_planets.py) in the decor
of « L'espace » (Color 1.5): the five that were there drawn again, Mercury,
Venus, Uranus and Neptune added. Runs again without harm: what it places is
named, and replaced."""
import json, pathlib, xml.etree.ElementTree as T

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parent / "art/univers/espace"
INK = "#293d4b"
PLANETS = json.loads((HERE / "planets-decor.json").read_text())
# key: (picture, x, y, radius, width of the outline)
PLACES = {
    "mercure": ("gauche", 118, 40, 8.6, 1.8),
    "venus": ("gauche", 147, 96, 15, 2.1),
    "terre": ("gauche", 196, 158, 29, 2.4),
    "lune": ("gauche", 244, 110, 13, 2.1),
    "saturne": ("gauche", 118, 326, 33, 2.4),
    "mars": ("droite", 846, 66, 18, 2.2),
    "jupiter": ("droite", 992, 96, 47, 2.4),
    "uranus": ("droite", 1017, 199, 21, 2.2),
    "neptune": ("droite", 868, 142, 20, 2.2),
}
# What stood there before Color 1.5, by the place of its group.
BEFORE = {
    "gauche": ["translate(196.0 158.0)", "translate(244.0 110.0)", "translate(118.0 326.0)"],
    "droite": ["translate(846.0 66.0)", "translate(992.0 96.0)"],
}
# The four large moons of Jupiter, on the line of its equator, with their real
# proportions between them and their colours (Galileo, NASA): Ganymede, Io,
# Europa, Callisto.
MOONS = [(-67, 3.5, 3.4, "#b0a390"), (-55.5, 2.9, 2.4, "#e8cf6f"),
         (55, -2.9, 2.0, "#ece6d8"), (62.5, -3.3, 3.1, "#81766b")]
NS = "http://www.w3.org/2000/svg"
T.register_namespace("", NS)


def path(d, **attributes):
    return T.Element(f"{{{NS}}}path", {"d": d, **attributes})


def group(key):
    picture, x, y, radius, width = PLACES[key]
    planet = PLANETS[key]
    scale = radius / 100
    turn = f" rotate({planet['penche']})" if "penche" in planet else ""
    g = T.Element(f"{{{NS}}}g", {"id": key, "transform": f"translate({x} {y}){turn} scale({scale:g})"})
    line = {"fill": "none", "stroke": INK, "stroke-width": f"{width / scale:.3g}",
            "stroke-linecap": "round", "stroke-linejoin": "round"}
    rx, ry = planet["r"]
    edge = T.Element(f"{{{NS}}}ellipse", {"rx": f"{rx:g}", "ry": f"{ry:.4g}", **line})
    if "globe" in planet:
        for d, colour in planet["derriere"]:
            g.append(path(d, fill=colour))
        for d in planet["traits_derriere"]:
            g.append(path(d, **line))
        for d, colour in planet["globe"]:
            g.append(path(d, fill=colour))
        g.append(edge)
        for d, colour in planet["devant"]:
            g.append(path(d, fill=colour))
        for d in planet["traits_devant"]:
            g.append(path(d, **line))
    else:
        for d, colour in planet["formes"]:
            g.append(path(d, fill=colour))
        g.append(edge)
    return g


for picture in ("gauche", "droite"):
    file = OUT / f"{picture}.svg"
    tree = T.parse(file)
    root = tree.getroot()
    for child in list(root):
        if child.get("id") in (*PLACES, "lunes-de-jupiter") or child.get("transform") in BEFORE[picture]:
            root.remove(child)
    for key, place in PLACES.items():
        if place[0] == picture:
            root.append(group(key))
            if key == "jupiter":
                moons = T.SubElement(root, f"{{{NS}}}g", {
                    "id": "lunes-de-jupiter", "transform": f"translate({place[1]} {place[2]})"})
                for x, y, radius, colour in MOONS:
                    T.SubElement(moons, f"{{{NS}}}circle", {
                        "cx": f"{x}", "cy": f"{y}", "r": f"{radius}", "fill": colour,
                        "stroke": INK, "stroke-width": "1"})
    file.write_text(T.tostring(root, encoding="unicode") + "\n")
    print(picture, file.stat().st_size)

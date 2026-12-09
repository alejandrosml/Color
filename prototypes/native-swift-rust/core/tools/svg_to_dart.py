#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Color — writes the pictures of the tools of Color 1.3 (core/art/interface)
# as Dart drawing code, shape for shape: lib/tool_pictures.dart of the Flutter
# interface draws them without the core's catalogue, as the files draw them.
# The SVG files stay the reference: make them again with make_tool_art.py,
# then run this script.
#
# What it understands is what those files use: groups with translate, rotate
# and scale, rect (rounded), circle, ellipse, path (M L H V C A Z, absolute or
# relative), fill, stroke, its width, caps, joins and dashes, fill-rule.
# Dashes are cut along the outline as usvg makes it (a rounded rectangle
# starts after its top-left corner), which is how the core cuts them.

import math
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

HERE = pathlib.Path(__file__).resolve().parent
ART = HERE.parent / 'art' / 'interface'
OUT = HERE.parents[2] / 'flutter-rust' / 'lib' / 'tool_pictures.dart'

# Dart function, SVG file.
PICTURES = [
    ('paintBrushPicture', 'pinceau'),
    ('paintLinePicture', 'ligne'),
    ('paintRectanglePicture', 'rectangle'),
    ('paintEllipsePicture', 'ovale'),
    ('paintTextPicture', 'texte'),
    ('paintStampPicture', 'tampon'),
    ('paintFillPicture', 'remplir'),
    ('paintEraserPicture', 'gomme'),
    ('paintSelectPicture', 'choisir'),
]

SVG = '{http://www.w3.org/2000/svg}'


def num(value):
    text = f'{float(value):.4f}'.rstrip('0').rstrip('.')
    if text in ('-0', ''):
        text = '0'
    if '.' not in text:
        text += '.0'
    return text


def colour(value):
    value = value.strip()
    if value.startswith('#'):
        digits = value[1:]
        if len(digits) == 3:
            digits = ''.join(c * 2 for c in digits)
        return f'0xff{digits.lower()}'
    names = {'white': 'ffffff', 'black': '000000'}
    if value in names:
        return f'0xff{names[value]}'
    raise SystemExit(f'couleur inconnue : {value}')


def path_commands(d):
    tokens = re.findall(r'[MmLlHhVvCcAaZz]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?', d)
    out = []
    i = 0
    command = None
    cx = cy = 0.0
    start = (0.0, 0.0)

    def take(count):
        nonlocal i
        values = [float(tokens[i + k]) for k in range(count)]
        i += count
        return values

    while i < len(tokens):
        token = tokens[i]
        if re.match(r'[A-Za-z]', token):
            command = token
            i += 1
            if command in 'Zz':
                out.append('..close()')
                cx, cy = start
                continue
        elif command is None:
            raise SystemExit(f'chemin invalide : {d}')
        relative = command.islower()
        upper = command.upper()
        if upper == 'M':
            x, y = take(2)
            if relative:
                x, y = cx + x, cy + y
            out.append(f'..moveTo({num(x)}, {num(y)})')
            cx, cy = x, y
            start = (x, y)
            command = 'l' if relative else 'L'
        elif upper == 'L':
            x, y = take(2)
            if relative:
                x, y = cx + x, cy + y
            out.append(f'..lineTo({num(x)}, {num(y)})')
            cx, cy = x, y
        elif upper == 'H':
            (x,) = take(1)
            if relative:
                x = cx + x
            out.append(f'..lineTo({num(x)}, {num(cy)})')
            cx = x
        elif upper == 'V':
            (y,) = take(1)
            if relative:
                y = cy + y
            out.append(f'..lineTo({num(cx)}, {num(y)})')
            cy = y
        elif upper == 'C':
            x1, y1, x2, y2, x, y = take(6)
            if relative:
                x1, y1, x2, y2, x, y = cx + x1, cy + y1, cx + x2, cy + y2, cx + x, cy + y
            out.append(
                f'..cubicTo({num(x1)}, {num(y1)}, {num(x2)}, {num(y2)}, {num(x)}, {num(y)})'
            )
            cx, cy = x, y
        elif upper == 'A':
            rx, ry, rotation, large, sweep, x, y = take(7)
            if relative:
                x, y = cx + x, cy + y
            out.append(
                f'..arcToPoint(const Offset({num(x)}, {num(y)}), '
                f'radius: const Radius.elliptical({num(rx)}, {num(ry)}), '
                f'rotation: {num(rotation)}, largeArc: {str(bool(large)).lower()}, '
                f'clockwise: {str(bool(sweep)).lower()})'
            )
            cx, cy = x, y
        else:
            raise SystemExit(f'commande de chemin non prise en charge : {command}')
    return out


def rounded_rect_path(x, y, w, h, rx, ry):
    """The outline usvg makes of a rounded rectangle, in its order."""
    def arc(ex, ey):
        return (
            f'..arcToPoint(const Offset({num(ex)}, {num(ey)}), '
            f'radius: const Radius.elliptical({num(rx)}, {num(ry)}), clockwise: true)'
        )
    return [
        f'..moveTo({num(x + rx)}, {num(y)})',
        f'..lineTo({num(x + w - rx)}, {num(y)})',
        arc(x + w, y + ry),
        f'..lineTo({num(x + w)}, {num(y + h - ry)})',
        arc(x + w - rx, y + h),
        f'..lineTo({num(x + rx)}, {num(y + h)})',
        arc(x, y + h - ry),
        f'..lineTo({num(x)}, {num(y + ry)})',
        arc(x + rx, y),
        '..close()',
    ]


INHERITED = ('fill', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin',
             'stroke-dasharray', 'fill-rule')


def transforms(value):
    lines = []
    for name, args in re.findall(r'(\w+)\(([^)]*)\)', value):
        values = [float(v) for v in re.split(r'[\s,]+', args.strip()) if v]
        if name == 'translate':
            tx = values[0]
            ty = values[1] if len(values) > 1 else 0.0
            lines.append(f'canvas.translate({num(tx)}, {num(ty)});')
        elif name == 'scale':
            sx = values[0]
            sy = values[1] if len(values) > 1 else sx
            lines.append(f'canvas.scale({num(sx)}, {num(sy)});')
        elif name == 'rotate':
            # rotate(a cx cy) turns about (cx, cy).
            centre = values[1:3] if len(values) == 3 else None
            if centre:
                lines.append(f'canvas.translate({num(centre[0])}, {num(centre[1])});')
            lines.append(f'canvas.rotate({num(math.radians(values[0]))});')
            if centre:
                lines.append(f'canvas.translate({num(-centre[0])}, {num(-centre[1])});')
        else:
            raise SystemExit(f'transformation non prise en charge : {name}')
    return lines


class Writer:
    def __init__(self):
        self.lines = []
        self.depth = 1

    def emit(self, line):
        self.lines.append('  ' * self.depth + line)

    def element(self, node, style):
        tag = node.tag.replace(SVG, '')
        if tag in ('title', 'desc'):
            return
        style = dict(style)
        for key in INHERITED:
            if key in node.attrib:
                style[key] = node.attrib[key]
        moved = 'transform' in node.attrib
        if moved:
            self.emit('canvas.save();')
            for line in transforms(node.attrib['transform']):
                self.emit(line)
        if tag == 'g':
            for child in node:
                self.element(child, style)
        else:
            self.shape(tag, node.attrib, style)
        if moved:
            self.emit('canvas.restore();')

    def paints(self, style):
        fill = style.get('fill', '#000000')
        stroke = style.get('stroke', 'none')
        fill_paint = None if fill == 'none' else f'_fill({colour(fill)})'
        stroke_paint = None
        dashes = None
        if stroke != 'none':
            width = float(style.get('stroke-width', '1'))
            cap = {'butt': 'StrokeCap.butt', 'round': 'StrokeCap.round',
                   'square': 'StrokeCap.square'}[style.get('stroke-linecap', 'butt')]
            join = {'miter': 'StrokeJoin.miter', 'round': 'StrokeJoin.round',
                    'bevel': 'StrokeJoin.bevel'}[style.get('stroke-linejoin', 'miter')]
            stroke_paint = f'_stroke({colour(stroke)}, {num(width)}, {cap}, {join})'
            if style.get('stroke-dasharray', 'none') != 'none':
                dashes = [float(v) for v in re.split(r'[\s,]+', style['stroke-dasharray'].strip())]
                if len(dashes) % 2:
                    dashes = dashes * 2
        return fill_paint, stroke_paint, dashes

    def draw_path(self, commands, style, fill_paint, stroke_paint, dashes):
        even_odd = style.get('fill-rule') == 'evenodd'
        self.emit('{')
        self.depth += 1
        self.emit('final path = Path()')
        for command in commands:
            self.emit('  ' + command)
        self.lines[-1] += ';'
        if even_odd:
            self.emit('path.fillType = PathFillType.evenOdd;')
        if fill_paint:
            self.emit(f'canvas.drawPath(path, {fill_paint});')
        if stroke_paint:
            if dashes:
                dart = ', '.join(num(v) for v in dashes)
                self.emit(f'canvas.drawPath(_dashed(path, const [{dart}]), {stroke_paint});')
            else:
                self.emit(f'canvas.drawPath(path, {stroke_paint});')
        self.depth -= 1
        self.emit('}')

    def shape(self, tag, a, style):
        fill_paint, stroke_paint, dashes = self.paints(style)
        if tag == 'rect':
            x, y = float(a.get('x', 0)), float(a.get('y', 0))
            w, h = float(a['width']), float(a['height'])
            rx = a.get('rx')
            ry = a.get('ry')
            if rx is None and ry is not None:
                rx = ry
            if ry is None and rx is not None:
                ry = rx
            rx = min(float(rx or 0), w / 2)
            ry = min(float(ry or 0), h / 2)
            if dashes or (rx and rx != ry):
                commands = (rounded_rect_path(x, y, w, h, rx, ry) if rx else [
                    f'..moveTo({num(x)}, {num(y)})', f'..lineTo({num(x + w)}, {num(y)})',
                    f'..lineTo({num(x + w)}, {num(y + h)})', f'..lineTo({num(x)}, {num(y + h)})',
                    '..close()'])
                self.draw_path(commands, style, fill_paint, stroke_paint, dashes)
                return
            rect = f'const Rect.fromLTWH({num(x)}, {num(y)}, {num(w)}, {num(h)})'
            for paint in (fill_paint, stroke_paint):
                if not paint:
                    continue
                if rx:
                    self.emit(
                        f'canvas.drawRRect(RRect.fromRectAndRadius({rect}, '
                        f'const Radius.circular({num(rx)})), {paint});'
                    )
                else:
                    self.emit(f'canvas.drawRect({rect}, {paint});')
        elif tag == 'circle':
            cx, cy, r = float(a.get('cx', 0)), float(a.get('cy', 0)), float(a['r'])
            if dashes:
                raise SystemExit('cercle en pointillés non pris en charge')
            for paint in (fill_paint, stroke_paint):
                if paint:
                    self.emit(f'canvas.drawCircle(const Offset({num(cx)}, {num(cy)}), {num(r)}, {paint});')
        elif tag == 'ellipse':
            cx, cy = float(a.get('cx', 0)), float(a.get('cy', 0))
            rx, ry = float(a['rx']), float(a['ry'])
            if dashes:
                raise SystemExit('ellipse en pointillés non prise en charge')
            for paint in (fill_paint, stroke_paint):
                if paint:
                    self.emit(
                        f'canvas.drawOval(Rect.fromCenter(center: const Offset({num(cx)}, {num(cy)}), '
                        f'width: {num(2 * rx)}, height: {num(2 * ry)}), {paint});'
                    )
        elif tag == 'path':
            self.draw_path(path_commands(a['d']), style, fill_paint, stroke_paint, dashes)
        else:
            raise SystemExit(f'élément non pris en charge : {tag}')


def main():
    parts = [
        '// SPDX-License-Identifier: MIT',
        '// Written by core/tools/svg_to_dart.py from the SVG files of the tools',
        '// (core/art/interface, Color 1.3): each function draws its file shape',
        '// for shape, in its grid of 64 units, for a core without its catalogue.',
        '// Do not edit: make the pictures again, then run the script.',
        "import 'dart:ui';",
        '',
    ]
    for function, name in PICTURES:
        root = ET.parse(ART / f'{name}.svg').getroot()
        if root.attrib.get('viewBox') != '0 0 64 64':
            raise SystemExit(f'{name}.svg : grille inattendue')
        writer = Writer()
        for child in root:
            writer.element(child, {})
        parts.append(f'/// {name}.svg')
        parts.append(f'void {function}(Canvas canvas) {{')
        parts.extend(writer.lines)
        parts.append('}')
        parts.append('')
    parts += [
        'Paint _fill(int argb) => Paint()..color = Color(argb);',
        '',
        'Paint _stroke(int argb, double width, StrokeCap cap, StrokeJoin join) =>',
        '    Paint()',
        '      ..color = Color(argb)',
        '      ..style = PaintingStyle.stroke',
        '      ..strokeWidth = width',
        '      ..strokeCap = cap',
        '      ..strokeJoin = join;',
        '',
        '/// The dashes of [path], cut along each of its contours from its start,',
        '/// as the core cuts them: [pattern] alternates dashes and gaps.',
        'Path _dashed(Path path, List<double> pattern) {',
        '  final dashes = Path();',
        '  for (final metric in path.computeMetrics()) {',
        '    var distance = 0.0;',
        '    var index = 0;',
        '    while (distance < metric.length) {',
        '      final length = pattern[index % pattern.length];',
        '      if (index.isEven) {',
        '        dashes.addPath(',
        '          metric.extractPath(distance, distance + length),',
        '          Offset.zero,',
        '        );',
        '      }',
        '      distance += length;',
        '      index++;',
        '    }',
        '  }',
        '  return dashes;',
        '}',
    ]
    OUT.write_text('\n'.join(parts) + '\n', encoding='utf-8')
    print(f'écrit : {OUT}')


if __name__ == '__main__':
    sys.exit(main())

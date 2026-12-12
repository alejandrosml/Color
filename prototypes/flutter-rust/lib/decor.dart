// SPDX-License-Identifier: MIT
// The decor of a universe (Color 1.2): what is drawn around the sheet. The
// core hands over its description and its pictures (src/universes.rs); this
// file reads them, says where each piece stands in a frame of any size, and
// paints them.
//
// A decor is drawn in a frame of its own (1061 × 407 for the first ones),
// the sheet in its middle. What stands on the left of the sheet stays
// against the left edge of the frame, what stands on its right against the
// right edge, what lies under it stays under its middle, and everything
// stands on the bottom edge. The ground fills the frame. A child must be
// able to see everything (the owner, 11 November 2026): when the sheet at
// rest leaves less room beside it than the decor was drawn for, the decor
// is made smaller rather than hidden under the sheet; where even half its
// size does not fit, the studio shows no decor at all (12 November 2026:
// a ground alone has no interest).
//
// Nothing of a decor goes beyond its frame (the owner, 12 November 2026):
// only the ground reaches the edges. [Decor.drawnBox] says what a piece
// draws, at any pose; test/universe_test.dart holds every piece to it.
//
// A decor may also be looked at without a sheet, on the whole screen
// ([DecorLayout.gaze]): its two sides come together, side by side or, on a
// tall screen, one above the other.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'decor_motion.dart';
import 'studio_colors.dart';
import 'vector_art.dart';

/// The edge a piece of the decor keeps to when the frame is wider or
/// narrower than the drawing.
enum DecorAnchor {
  left,
  middle,
  right;

  static DecorAnchor named(Object? name) =>
      values.firstWhere((anchor) => anchor.name == name, orElse: () => left);
}

/// What a piece is, beyond a picture at its place.
enum DecorRole {
  /// A picture, still or moving.
  plain,

  /// The ground: it fills the frame, and is repeated, mirrored, on a frame
  /// wider than it.
  ground,

  /// The sky of the moment of the day: the picture `<name>-<moment>`.
  sky,

  /// The two hands of a clock, at the time of the device.
  clock,
}

Rect? _rect(Object? json) {
  if (json is! List || json.length != 4) return null;
  if (!json.every(decorNumber)) return null;
  final values = [for (final value in json) (value as num).toDouble()];
  if (values[2] <= 0 || values[3] <= 0) return null;
  return Rect.fromLTWH(values[0], values[1], values[2], values[3]);
}

Offset? _point(Object? json) {
  if (json is! List || json.length != 2) return null;
  if (!json.every(decorNumber)) return null;
  return Offset((json[0] as num).toDouble(), (json[1] as num).toDouble());
}

/// An outline written as `[x, y, x, y, …]`: three points at least, or
/// nothing.
List<Offset> _outline(Object? json) {
  if (json is! List || json.length < 6 || json.length.isOdd) return const [];
  if (!json.every(decorNumber)) return const [];
  return [
    for (var index = 0; index < json.length; index += 2)
      Offset(
        (json[index] as num).toDouble(),
        (json[index + 1] as num).toDouble(),
      ),
  ];
}

Set<DayMoment>? _moments(Object? json) {
  if (json is! List) return null;
  return {for (final name in json) ?DayMoment.named(name)};
}

/// One piece of a decor.
class DecorPiece {
  const DecorPiece({
    required this.role,
    required this.anchor,
    this.picture,
    this.at,
    this.clip,
    this.moments,
    this.move,
    this.level = 1,
    this.clock,
  });

  final DecorRole role;
  final DecorAnchor anchor;

  /// The name of its picture among those of the universe; null for a clock.
  final String? picture;

  /// Where the picture is laid, in the frame of the decor; null for a
  /// picture drawn in that frame itself, which covers it whole.
  final Rect? at;

  /// What the piece never leaves: a cloud stays behind its window.
  final Rect? clip;

  /// The moments of the day it is shown at; null for always.
  final Set<DayMoment>? moments;
  final DecorMove? move;

  /// Shown from this level of movement on: 1 always, 2 from « Moyen », 3
  /// at « Maximum ».
  final int level;
  final DecorClock? clock;

  /// A piece that is painted at every image, above the ones that are kept
  /// in one picture: one that moves, or that tells the time.
  bool get live => move != null || role == DecorRole.clock;

  static DecorPiece? fromJson(Object? json) {
    if (json is! Map) return null;
    final role = switch (json['role']) {
      'ground' => DecorRole.ground,
      'sky' => DecorRole.sky,
      'clock' => DecorRole.clock,
      null => DecorRole.plain,
      _ => null,
    };
    // A piece of a kind this version does not know is left out alone.
    if (role == null) return null;
    final picture = json['picture'];
    final clock = role == DecorRole.clock ? DecorClock.fromJson(json) : null;
    if (role == DecorRole.clock ? clock == null : picture is! String) {
      return null;
    }
    final level = json['level'];
    return DecorPiece(
      role: role,
      anchor: DecorAnchor.named(json['anchor']),
      picture: picture is String ? picture : null,
      at: _rect(json['at']),
      clip: _rect(json['clip']),
      moments: _moments(json['moments']),
      move: DecorMove.fromJson(json['move']),
      level: level is int && level >= 1 && level <= 3 ? level : 1,
      clock: clock,
    );
  }
}

/// The hands of a clock of the decor: its centre, the length and the width
/// of each hand, their colour and that of the hub.
class DecorClock {
  const DecorClock({
    required this.centre,
    required this.hour,
    required this.minute,
    required this.ink,
    required this.hub,
  });
  final Offset centre;
  final Size hour;
  final Size minute;
  final Color ink;
  final Color hub;

  static DecorClock? fromJson(Map<Object?, Object?> json) {
    final centre = _point(json['centre']);
    final hour = _point(json['hour']);
    final minute = _point(json['minute']);
    if (centre == null || hour == null || minute == null) return null;
    if (hour.dx <= 0 || hour.dy <= 0 || minute.dx <= 0 || minute.dy <= 0) {
      return null;
    }
    return DecorClock(
      centre: centre,
      // Written length, then width.
      hour: Size(hour.dy, hour.dx),
      minute: Size(minute.dy, minute.dx),
      ink: StudioLook.parseColour(json['ink']) ?? const Color(0xff293d4b),
      hub: StudioLook.parseColour(json['hub']) ?? const Color(0xffd75e56),
    );
  }
}

/// What tints the room at one moment of the day.
class DecorVeil {
  const DecorVeil({this.multiply, this.gradient});

  /// A colour that darkens the room as a coloured glass would — outside
  /// the beam of the lamp, where colours stay bright.
  final Color? multiply;

  /// A light across the room: the angle of its line, in degrees from the
  /// top, clockwise, and its two colours.
  final (double angle, Color from, Color to)? gradient;

  static DecorVeil? fromJson(Object? json) {
    if (json is! Map) return null;
    final multiply = StudioLook.parseColour(json['multiply']);
    final list = json['gradient'];
    (double, Color, Color)? gradient;
    if (list is List && list.length == 3 && decorNumber(list[0])) {
      final from = StudioLook.parseColour(list[1]);
      final to = StudioLook.parseColour(list[2]);
      if (from != null && to != null) {
        gradient = ((list[0] as num).toDouble(), from, to);
      }
    }
    if (multiply == null && gradient == null) return null;
    return DecorVeil(multiply: multiply, gradient: gradient);
  }
}

/// For the tests that compare the two ways: the shade of a veil is laid
/// by [BlendMode.multiply] wherever it falls, as before step 6 of Color
/// 1.2.
@visibleForTesting
bool debugVeilMultiplies = false;

/// The paint that lays the shade [multiply] of a veil, as a coloured glass
/// would darken what is under it ([DecorVeil.multiply]).
///
/// [onOpaque] says that every pixel it is laid on lets nothing through:
/// the image that a decor keeps of its still pieces. There the product of
/// [BlendMode.multiply], d × (1 − a + a·c) for what is under d and the
/// shade c of opacity a, is exactly what [BlendMode.modulate] gives with
/// the colour 1 − a + a·c: the same picture, and the graphics processor
/// needs only what it is drawing on, where « multiply » makes it copy the
/// whole frame first at every image (20 to 40 ms of an image of the decor
/// that moves under the rendering without a graphics processor, step 6 of
/// Color 1.2). On anything else — a pixel that is half covered at the
/// edge of a picture is enough — the two differ: the blend of before.
Paint veilShadePaint(Color multiply, {required bool onOpaque}) {
  if (!onOpaque || debugVeilMultiplies) {
    return Paint()
      ..color = multiply
      ..blendMode = BlendMode.multiply;
  }
  return _modulating(multiply);
}

// The shade [multiply] laid by modulate: the colour 1 − a + a·c, opaque,
// multiplies each colour and keeps each opacity — on an opaque pixel what
// multiply gives ([veilShadePaint]), on a layer the shade of what it holds.
Paint _modulating(Color multiply) {
  final a = multiply.a;
  return Paint()
    ..color = Color.from(
      alpha: 1,
      red: 1 - a + a * multiply.r,
      green: 1 - a + a * multiply.g,
      blue: 1 - a + a * multiply.b,
      colorSpace: multiply.colorSpace,
    )
    ..blendMode = BlendMode.modulate;
}

/// The lamp of the desk: where its head turns, the direction of its light
/// in degrees (to the right, then down), half the opening of its beam, how
/// far from the pivot the rim of its shade is and half the width of that
/// rim, its bulb, what hides a part of that bulb, and the moments it is lit
/// at.
class DecorLamp {
  const DecorLamp({
    required this.anchor,
    required this.pivot,
    required this.angle,
    required this.half,
    required this.rim,
    required this.rimHalf,
    required this.bulb,
    required this.bulbRadius,
    required this.moments,
    this.hood = const [],
  });
  final DecorAnchor anchor;
  final Offset pivot;
  final double angle;
  final double half;
  final double rim;
  final double rimHalf;
  final Offset bulb;
  final double bulbRadius;
  final Set<DayMoment> moments;

  /// The outline of what stands in front of the bulb — the shade, up to the
  /// near edge of its rim, strokes included —, in units of the decor: the
  /// bulb comes out of the shade, and its light is never painted over this.
  /// Empty when nothing hides the bulb.
  final List<Offset> hood;

  static DecorLamp? fromJson(Object? json) {
    if (json is! Map) return null;
    final pivot = _point(json['pivot']);
    final bulb = _point(json['bulb']);
    double? number(String name) {
      final value = json[name];
      return decorNumber(value) ? (value as num).toDouble() : null;
    }

    final angle = number('angle');
    final half = number('half');
    final rim = number('rim');
    final rimHalf = number('rimHalf');
    final radius = number('bulbRadius');
    if (pivot == null ||
        bulb == null ||
        angle == null ||
        half == null ||
        rim == null ||
        rimHalf == null ||
        radius == null ||
        half <= 0 ||
        half >= 80 ||
        radius <= 0) {
      return null;
    }
    return DecorLamp(
      anchor: DecorAnchor.named(json['anchor']),
      pivot: pivot,
      angle: angle,
      half: half,
      rim: rim,
      rimHalf: rimHalf,
      bulb: bulb,
      bulbRadius: radius,
      moments: _moments(json['moments']) ?? const {},
      hood: _outline(json['hood']),
    );
  }
}

/// Something of the decor a child may ask the name of: where it is, its
/// name and one or two lines about it, in French; `tr` gives them in the
/// language of the interface.
class DecorName {
  const DecorName({
    required this.key,
    required this.anchor,
    required this.at,
    required this.frenchName,
    required this.frenchText,
  });
  final String key;
  final DecorAnchor anchor;
  final Rect at;
  final String frenchName;
  final String frenchText;

  static DecorName? fromJson(Object? json) {
    if (json is! Map) return null;
    final key = json['key'];
    final name = json['name'];
    final text = json['text'];
    final at = _rect(json['at']);
    if (key is! String || name is! String || text is! String || at == null) {
      return null;
    }
    if (name.isEmpty || text.isEmpty) return null;
    return DecorName(
      key: key,
      anchor: DecorAnchor.named(json['anchor']),
      at: at,
      frenchName: name,
      frenchText: text,
    );
  }
}

/// The decor of one universe.
class Decor {
  Decor._({
    required this.size,
    required this.sheet,
    required this.top,
    required this.groundAbove,
    required this.front,
    required this.pieces,
    required this.veils,
    required this.lamp,
    required this.names,
    this.hatName,
    required String Function() pictures,
  }) : _readPictures = pictures;

  /// The picture of the companion's hat in this universe (`"hat"`), drawn
  /// over the head of the companion seated (`logo`, 512 × 512) that the
  /// pebble « Mon dessin » shows; null for a universe without one.
  final String? hatName;

  /// The hat itself, or null.
  VectorPicture? get hat => hatName == null ? null : pictures[hatName];

  /// The frame the decor is drawn in.
  final Size size;

  /// Where the sheet was when the decor was drawn, in that frame.
  final Rect sheet;

  /// What fills the frame above the ground, where the frame is taller.
  final Color top;

  /// Whether the ground itself goes on above, mirrored, where the frame is
  /// taller (`"above": "ground"`): a sky of stars has no wall of one colour
  /// to rise above it.
  final bool groundAbove;

  /// The front of the ground, where it goes on, plain, under the line of
  /// the pebbles: its colour at the top, at the bottom, and the line of
  /// its edge (`front`, three colours). A decor that says nothing has the
  /// colour of its top there.
  final (Color, Color, Color) front;

  /// The pieces, from the back to the front.
  final List<DecorPiece> pieces;
  final Map<DayMoment, DecorVeil> veils;
  final DecorLamp? lamp;

  /// What a child may ask the name of, the largest first: a small thing
  /// that lies on a large one is found before it.
  final List<DecorName> names;

  String Function()? _readPictures;
  Map<String, VectorPicture>? _pictures;

  /// The pictures of the decor, by name: read on first use, and kept. Those
  /// of a universe of the core are asked of the core then (Color 1.4): only
  /// a universe that is worn or shown has them in memory.
  Map<String, VectorPicture> get pictures {
    final kept = _pictures;
    if (kept != null) return kept;
    final text = _readPictures?.call() ?? '';
    _readPictures = null;
    return _pictures = {
      for (final picture in VectorPicture.parseEach(text)) picture.key: picture,
    };
  }

  /// Whether the decor follows the hour: a sky, a clock, a light or a
  /// piece of some moments only.
  late final bool followsTheHour =
      veils.isNotEmpty ||
      lamp != null ||
      pieces.any(
        (piece) =>
            piece.role == DecorRole.sky ||
            piece.role == DecorRole.clock ||
            piece.moments != null,
      );

  /// Whether anything of it moves at some level.
  late final bool hasMovement = pieces.any((piece) => piece.move != null);

  /// The pieces kept in one picture: the ground, and every piece before the
  /// first one that is [DecorPiece.live].
  late final List<DecorPiece> still = [
    for (final piece in pieces.takeWhile((piece) => !piece.live)) piece,
  ];

  /// The pieces painted at every image, above the still ones.
  late final List<DecorPiece> live = pieces.sublist(still.length);

  /// The box of what [piece] draws at [pose], in the units of the decor:
  /// its picture laid where it stands, moved as the pose says, and cut by
  /// what it never leaves. A sky is that of [moment]; a clock is the round
  /// its hands sweep. Null for a piece that draws nothing.
  Rect? drawnBox(
    DecorPiece piece, {
    DecorPose pose = DecorPose.rest,
    DayMoment moment = DayMoment.jour,
  }) {
    Rect? box;
    if (piece.clock case final clock?) {
      box = Rect.fromCircle(
        center: clock.centre,
        radius: math.max(clock.hour.height, clock.minute.height) + 3,
      );
    } else {
      final name = piece.picture;
      final picture = name == null
          ? null
          : pictures[piece.role == DecorRole.sky
                ? '$name-${moment.name}'
                : name];
      if (picture == null) return null;
      // As VectorPicture.paint lays it: as large as its place allows, in
      // its middle.
      final place = piece.at ?? Offset.zero & size;
      final scale = math.min(
        place.width / picture.width,
        place.height / picture.height,
      );
      final dx = place.left + (place.width - picture.width * scale) / 2;
      final dy = place.top + (place.height - picture.height * scale) / 2;
      // The pose after the placing: one matrix for both.
      final moved = pose.matrixAbout(
        piece.move?.originX ?? 0,
        piece.move?.originY ?? 0,
      );
      final whole = Float64List(16)
        ..[10] = 1
        ..[15] = 1;
      if (moved == null) {
        whole
          ..[0] = scale
          ..[5] = scale
          ..[12] = dx
          ..[13] = dy;
      } else {
        whole
          ..[0] = moved[0] * scale
          ..[1] = moved[1] * scale
          ..[4] = moved[4] * scale
          ..[5] = moved[5] * scale
          ..[12] = moved[0] * dx + moved[4] * dy + moved[12]
          ..[13] = moved[1] * dx + moved[5] * dy + moved[13];
      }
      box = picture.drawnBounds(placed: whole);
    }
    final clip = piece.clip;
    if (box == null || clip == null) return box;
    return box.overlaps(clip) ? box.intersect(clip) : null;
  }

  /// The box of everything that lies under the sheet, pieces and named
  /// things, in the units of the decor; null when nothing does. When the
  /// decor is looked at without a sheet, it says whether those pieces fit
  /// between the two sides.
  late final Rect? middleBox = () {
    Rect? box;
    void add(Rect? other) {
      if (other != null) box = box?.expandToInclude(other) ?? other;
    }

    for (final piece in pieces) {
      if (piece.anchor == DecorAnchor.middle &&
          piece.role != DecorRole.ground) {
        add(drawnBox(piece));
      }
    }
    for (final name in names) {
      if (name.anchor == DecorAnchor.middle) add(name.at);
    }
    return box;
  }();

  /// What a description says, with the text of the pictures it names; null
  /// when it describes no decor that can be shown: no frame, or no ground.
  /// The decor that [json] describes, whose pictures are those [pictures]
  /// describes, in the format of the catalogue of the interface — or those
  /// [readPictures] gives, asked for at their first use only.
  static Decor? fromJson(
    Object? json, {
    String pictures = '',
    String Function()? readPictures,
  }) {
    if (json is! Map) return null;
    final size = _point(json['size']);
    if (size == null || size.dx < 16 || size.dy < 16) return null;
    final frame = Offset.zero & Size(size.dx, size.dy);
    final sheet = _rect(json['sheet']);
    final list = json['pieces'];
    final pieces = <DecorPiece>[
      if (list is List)
        for (final piece in list) ?DecorPiece.fromJson(piece),
    ];
    if (pieces.where((piece) => piece.role == DecorRole.ground).length != 1 ||
        pieces.first.role != DecorRole.ground) {
      return null;
    }
    final light = json['light'];
    final veils = <DayMoment, DecorVeil>{};
    if (light is Map && light['veils'] is Map) {
      (light['veils'] as Map).forEach((name, veil) {
        final moment = DayMoment.named(name);
        final read = DecorVeil.fromJson(veil);
        if (moment != null && read != null) veils[moment] = read;
      });
    }
    final named = json['names'];
    final names =
        <DecorName>[
          if (named is List)
            for (final name in named) ?DecorName.fromJson(name),
        ]..sort(
          (a, b) =>
              (a.at.width * a.at.height).compareTo(b.at.width * b.at.height),
        );
    final top =
        StudioLook.parseColour(json['top']) ?? StudioLook.classic.sheetBackdrop;
    final frontJson = json['front'];
    final frontColours = [
      if (frontJson is List)
        for (final colour in frontJson) ?StudioLook.parseColour(colour),
    ];
    return Decor._(
      size: frame.size,
      sheet: sheet != null && frame.contains(sheet.center)
          ? sheet.intersect(frame)
          : Rect.fromLTRB(
              frame.width * .25,
              frame.height * .06,
              frame.width * .75,
              frame.height * .93,
            ),
      top: top,
      groundAbove: json['above'] == 'ground',
      front: frontColours.length == 3
          ? (frontColours[0], frontColours[1], frontColours[2])
          : (top, top, top),
      pieces: List.unmodifiable(pieces),
      veils: Map.unmodifiable(veils),
      lamp: light is Map ? DecorLamp.fromJson(light['lamp']) : null,
      names: List.unmodifiable(names),
      hatName: json['hat'] is String && (json['hat'] as String).isNotEmpty
          ? json['hat'] as String
          : null,
      pictures: readPictures ?? () => pictures,
    );
  }
}

/// How the two sides of a decor are laid when it is looked at without a
/// sheet ([DecorLayout.gaze]).
enum DecorGazeArrangement {
  /// Side by side, as around a sheet: the left one against the left edge,
  /// the right one against the right edge.
  beside,

  /// One above the other, each with its own ground: for a tall screen,
  /// where they would be too small side by side.
  stacked,
}

/// A part of the frame that a ground fills: the whole frame around a
/// sheet; one of two floors when the sides of the decor are one above the
/// other.
@immutable
class DecorBand {
  const DecorBand(this.rect, this.groundLeft);

  /// The part of the frame: the ground stands on its bottom edge.
  final Rect rect;

  /// The left edge, in the frame, of the ground as it was drawn; it is
  /// repeated, mirrored, on each side of it.
  final double groundLeft;

  @override
  bool operator ==(Object other) =>
      other is DecorBand &&
      other.rect == rect &&
      other.groundLeft == groundLeft;

  @override
  int get hashCode => Object.hash(rect, groundLeft);
}

/// Where a decor stands in a frame: its scale, where each of its sides is,
/// and whether its pieces are shown.
@immutable
class DecorLayout {
  const DecorLayout._({
    required this.frame,
    required this.decor,
    required this.scale,
    required this.pieces,
    required this.under,
    required this._leftOfLeft,
    required this._leftOfMiddle,
    required this._leftOfRight,
    required this._topOfLeft,
    required this._topOfRest,
    required this.bands,
    this.arrangement = DecorGazeArrangement.beside,
  });

  /// The decor in a [frame], around a sheet that lies at [sheetAtRest] when
  /// the whole of it is shown: as large as the height of the frame allows,
  /// and smaller when the sheet leaves less room beside it than the pieces
  /// of the sides need.
  ///
  /// [clearTop]: what is kept of the top of the frame — the pebbles of
  /// Color 1.2 float there — where the pieces do not go. [smallest]: the
  /// frame is a whole window, far taller than the decor needs: the pieces
  /// are then shown down to this scale, whatever the height would allow.
  factory DecorLayout({
    required Size frame,
    required Rect sheetAtRest,
    required Size decor,
    required Rect decorSheet,
    double clearTop = 0,
    double? smallest,
  }) {
    final full = math.max(0.0, frame.height - clearTop) / decor.height;
    final room = math.max(
      0.0,
      math.min(sheetAtRest.left, frame.width - sheetAtRest.right),
    );
    final need = math.max(decorSheet.left, decor.width - decorSheet.right);
    final fitting = need <= 0 ? full : room / need;
    final pieces = smallest == null
        ? fitting >= full * minimumShare
        : math.min(full, fitting) >= smallest;
    final scale = pieces ? math.min(full, fitting) : full;
    // What lies under the sheet was drawn in the band that the sheet leaves
    // at the bottom of the frame. Where the sheet comes lower, it would be
    // hidden under it: it is then left out, with its name.
    final band = (decor.height - decorSheet.bottom) * scale;
    final below = frame.height - sheetAtRest.bottom;
    // The middle of the sheet at rest in the frame is the middle of the
    // sheet of the decor.
    final middle = sheetAtRest.center.dx - decorSheet.center.dx * scale;
    final top = frame.height - decor.height * scale;
    return DecorLayout._(
      frame: frame,
      decor: decor,
      scale: scale,
      pieces: pieces && frame.width > 0 && frame.height > 0,
      under: band <= 0 || below >= band * underShare,
      leftOfLeft: 0,
      leftOfMiddle: middle,
      leftOfRight: frame.width - decor.width * scale,
      topOfLeft: top,
      topOfRest: top,
      bands: [DecorBand(Offset.zero & frame, middle)],
    );
  }

  /// The decor looked at without a sheet, on the whole of [frame] (Color
  /// 1.2, « les décors à contempler »): its two sides come together, as
  /// large as the frame allows without anything going beyond it.
  ///
  /// Side by side when that is not much smaller; on a tall frame, the left
  /// side above the right one, each on its own ground. [safe] is what the
  /// device hides at the left, the right and the top of the frame — a
  /// notch, a status bar: the pieces keep away from it, the ground goes
  /// under it. Nothing is kept away from the bottom: the pieces stand on
  /// the ground, which stands on the bottom edge.
  ///
  /// What lies under the sheet ([middle], in the units of the decor) is
  /// shown between the two sides when they leave room for it, and not at
  /// all otherwise: it never covers them.
  factory DecorLayout.gaze({
    required Size frame,
    EdgeInsets safe = EdgeInsets.zero,
    required Size decor,
    required Rect decorSheet,
    Rect? middle,
    DecorGazeArrangement? arrangement,
  }) {
    final roomWidth = math.max(0.0, frame.width - safe.left - safe.right);
    final roomHeight = math.max(0.0, frame.height - safe.top);
    final leftNeed = math.max(1.0, decorSheet.left);
    final rightNeed = math.max(1.0, decor.width - decorSheet.right);
    final beside = math.min(
      roomHeight / decor.height,
      roomWidth / (leftNeed + rightNeed),
    );
    final stacked = math.min(
      roomWidth / math.max(leftNeed, rightNeed),
      roomHeight / 2 / decor.height,
    );
    final chosen =
        arrangement ??
        (stacked > beside * stackedGain
            ? DecorGazeArrangement.stacked
            : DecorGazeArrangement.beside);
    final shown = frame.width > 0 && frame.height > 0 && beside > 0;
    final centre = safe.left + roomWidth / 2;
    if (chosen == DecorGazeArrangement.stacked) {
      final scale = stacked;
      final floor = frame.height - decor.height * scale;
      final ground = centre - decor.width * scale / 2;
      return DecorLayout._(
        frame: frame,
        decor: decor,
        scale: scale,
        pieces: shown,
        under: false,
        leftOfLeft: safe.left,
        leftOfMiddle: ground,
        leftOfRight: frame.width - safe.right - decor.width * scale,
        topOfLeft: floor - decor.height * scale,
        topOfRest: floor,
        bands: [
          DecorBand(Rect.fromLTRB(0, 0, frame.width, floor), ground),
          DecorBand(Rect.fromLTRB(0, floor, frame.width, frame.height), ground),
        ],
        arrangement: DecorGazeArrangement.stacked,
      );
    }
    final scale = beside;
    final gap = roomWidth - (leftNeed + rightNeed) * scale;
    final top = frame.height - decor.height * scale;
    return DecorLayout._(
      frame: frame,
      decor: decor,
      scale: scale,
      pieces: shown,
      under: middle != null && gap >= (middle.width + 2 * gazeMargin) * scale,
      leftOfLeft: safe.left,
      // The middle of what lies under the sheet, in the middle of the
      // frame.
      leftOfMiddle: centre - (middle?.center.dx ?? decor.width / 2) * scale,
      leftOfRight: frame.width - safe.right - decor.width * scale,
      topOfLeft: top,
      topOfRest: top,
      bands: [DecorBand(Offset.zero & frame, centre - decor.width * scale / 2)],
    );
  }

  /// Below this share of the size the height allows, the pieces of a decor
  /// are too small to be looked at: the studio shows no decor.
  static const minimumShare = .45;

  /// With less than this share of the band that was drawn for it under
  /// the sheet, what lies there is not shown: a child must see everything.
  static const underShare = .5;

  /// One above the other only when the decor is this much larger so: side
  /// by side is how it was drawn.
  static const stackedGain = 1.15;

  /// In a frame that is the whole window (the pebbles of Color 1.2), the
  /// smallest scale at which the pieces of a decor are still looked at.
  static const smallestInWindow = .6;

  /// What is kept free, in units of the decor, on each side of what lies
  /// between the two sides of a decor that is looked at.
  static const gazeMargin = 8.0;

  final Size frame;
  final Size decor;

  /// Pixels of the frame for one unit of the decor.
  final double scale;

  /// Whether the pieces are shown: they are not where they would be too
  /// small to be looked at.
  final bool pieces;

  /// Whether what lies under the sheet is shown: the sheet leaves room for
  /// it, or — without a sheet — the two sides do.
  final bool under;

  /// Where the grounds are laid, from the top of the frame down.
  final List<DecorBand> bands;

  /// How the two sides stand: always [DecorGazeArrangement.beside] around
  /// a sheet.
  final DecorGazeArrangement arrangement;

  final double _leftOfLeft;
  final double _leftOfMiddle;
  final double _leftOfRight;
  final double _topOfLeft;
  final double _topOfRest;

  /// Whether what keeps to [anchor] is shown, a piece or a named thing.
  bool shows(DecorAnchor anchor) =>
      pieces && (anchor != DecorAnchor.middle || under);

  /// The left edge, in the frame, of what is drawn at x = 0 of the decor
  /// and keeps to [anchor].
  double left(DecorAnchor anchor) => switch (anchor) {
    DecorAnchor.left => _leftOfLeft,
    DecorAnchor.right => _leftOfRight,
    DecorAnchor.middle => _leftOfMiddle,
  };

  /// The top edge, in the frame, of what is drawn at y = 0 of the decor
  /// and keeps to [anchor].
  double top(DecorAnchor anchor) =>
      anchor == DecorAnchor.left ? _topOfLeft : _topOfRest;

  /// The place in the frame of [box] of the decor, for a piece that keeps
  /// to [anchor].
  Rect place(Rect box, DecorAnchor anchor) => Rect.fromLTWH(
    left(anchor) + box.left * scale,
    top(anchor) + box.top * scale,
    box.width * scale,
    box.height * scale,
  );

  Offset point(Offset at, DecorAnchor anchor) =>
      Offset(left(anchor) + at.dx * scale, top(anchor) + at.dy * scale);

  @override
  bool operator ==(Object other) =>
      other is DecorLayout &&
      other.frame == frame &&
      other.decor == decor &&
      other.scale == scale &&
      other.pieces == pieces &&
      other.under == under &&
      other.arrangement == arrangement &&
      other._leftOfLeft == _leftOfLeft &&
      other._leftOfMiddle == _leftOfMiddle &&
      other._leftOfRight == _leftOfRight &&
      other._topOfLeft == _topOfLeft &&
      other._topOfRest == _topOfRest &&
      listEquals(other.bands, bands);

  @override
  int get hashCode => Object.hash(
    frame,
    decor,
    scale,
    pieces,
    under,
    arrangement,
    _leftOfLeft,
    _leftOfMiddle,
    _leftOfRight,
    _topOfLeft,
    _topOfRest,
    Object.hashAll(bands),
  );
}

/// Paints a decor. Nothing here keeps time or listens to anything: the
/// time, the moment and the level of movement are given at every call.
class DecorPainting {
  DecorPainting(this.decor, this.layout);
  final Decor decor;
  final DecorLayout layout;

  /// What a ground covers of the one beside it, in pixels of the frame.
  static const _groundOverlap = .75;

  bool _shown(DecorPiece piece, DayMoment moment, DecorMotion motion) =>
      layout.shows(piece.anchor) &&
      (piece.moments?.contains(moment) ?? true) &&
      (piece.level == 1 || motion.rank >= piece.level);

  /// How far the pieces that move go between [from] and [to] seconds at
  /// [motion], at [moment]: the longest way that a corner of where one of
  /// them paints travels, in logical pixels of the frame. A piece that
  /// fades counts a fifth of a pixel for every step of 255 of its opacity.
  /// What tells the view whether a new image would show anything (Color
  /// 1.4: the decor beats as fast as it moves, and no faster).
  double travel(double from, double to, DecorMotion motion, DayMoment moment) {
    if (!layout.pieces || !motion.moves) return 0;
    var farthest = 0.0;
    for (final piece in decor.live) {
      final move = piece.move;
      if (move == null || piece.clock != null) continue;
      if (!_shown(piece, moment, motion)) continue;
      final picture = _pictureOf(piece, moment);
      if (picture == null) continue;
      final ink = picture.inkIn(piece.at ?? Offset.zero & decor.size);
      final before = move.poseAt(from, motion);
      final after = move.poseAt(to, motion);
      final a = before.matrixAbout(move.originX, move.originY);
      final b = after.matrixAbout(move.originX, move.originY);
      Offset place(Float64List? m, Offset p) => m == null
          ? p
          : Offset(
              m[0] * p.dx + m[4] * p.dy + m[12],
              m[1] * p.dx + m[5] * p.dy + m[13],
            );
      for (final corner in [
        ink.topLeft,
        ink.topRight,
        ink.bottomLeft,
        ink.bottomRight,
      ]) {
        final way = (place(b, corner) - place(a, corner)).distance;
        farthest = math.max(farthest, way * layout.scale);
      }
      farthest = math.max(
        farthest,
        (after.opacity - before.opacity).abs() * 255 / 5,
      );
    }
    return farthest;
  }

  // The frame of the decor, laid for [anchor]: one unit of the decor is
  // one unit of the canvas until the matching restore.
  void _enter(Canvas canvas, DecorAnchor anchor) {
    canvas.save();
    canvas.translate(layout.left(anchor), layout.top(anchor));
    canvas.scale(layout.scale);
  }

  void _paintPicture(
    Canvas canvas,
    DecorPiece piece,
    VectorPicture picture,
    DecorPose pose,
  ) {
    _enter(canvas, piece.anchor);
    final clip = piece.clip;
    if (clip != null) canvas.clipRect(clip);
    final matrix = pose.matrixAbout(
      piece.move?.originX ?? 0,
      piece.move?.originY ?? 0,
    );
    if (matrix != null) canvas.transform(matrix);
    final faded = pose.opacity < 1;
    final box = piece.at ?? Offset.zero & decor.size;
    if (faded) {
      canvas.saveLayer(
        box.inflate(8),
        Paint()..color = Color.fromRGBO(0, 0, 0, pose.opacity.clamp(0.0, 1.0)),
      );
    }
    picture.paint(canvas, box);
    if (faded) canvas.restore();
    canvas.restore();
  }

  VectorPicture? _pictureOf(DecorPiece piece, DayMoment moment) {
    final name = piece.picture;
    if (name == null) return null;
    return decor.pictures[piece.role == DecorRole.sky
        ? '$name-${moment.name}'
        : name];
  }

  /// The ground and the still pieces, at [moment]: what is kept in one
  /// picture between two changes of the frame or of the moment.
  void paintStill(Canvas canvas, DayMoment moment) {
    final frame = Offset.zero & layout.frame;
    canvas.save();
    canvas.clipRect(frame);
    canvas.drawRect(frame, Paint()..color = decor.top);
    final ground = decor.pictures[decor.pieces.first.picture];
    if (ground != null) {
      // On the bottom edge of each band; on a band wider than it, again on
      // each side, mirrored: its edges meet themselves.
      final width = decor.size.width * layout.scale;
      final box = Offset.zero & decor.size;
      for (final band in layout.bands) {
        if (band.rect.isEmpty || width <= 0) continue;
        canvas.save();
        canvas.clipRect(band.rect);
        final first = band.groundLeft;
        final top = band.rect.bottom - decor.size.height * layout.scale;
        final height = decor.size.height * layout.scale;
        // One row on the bottom edge; and, for a ground that goes on above
        // (a sky of stars), as many rows as the band is tall, each one the
        // mirror of the one under it.
        final rows = decor.groundAbove && height > 0
            ? math.max(1, ((top - band.rect.top) / height).ceil() + 1)
            : 1;
        for (var row = 0; row < rows; row++) {
          var tile = ((band.rect.left - first) / width).floor();
          while (first + tile * width < band.rect.right) {
            canvas.save();
            // Each one a hair wider than its place, over its neighbours:
            // two edges that only meet let the colour behind them show
            // through as a thin line, where they fall between two pixels.
            canvas.translate(
              first + tile * width - _groundOverlap,
              top - row * height - (row == 0 ? 0 : _groundOverlap),
            );
            canvas.scale(
              (width + 2 * _groundOverlap) / width,
              row == 0 ? 1 : (height + 2 * _groundOverlap) / height,
            );
            canvas.scale(layout.scale);
            if (tile.isOdd) {
              canvas.translate(decor.size.width, 0);
              canvas.scale(-1, 1);
            }
            if (row.isOdd) {
              canvas.translate(0, decor.size.height);
              canvas.scale(1, -1);
            }
            ground.paint(canvas, box);
            canvas.restore();
            tile++;
          }
        }
        canvas.restore();
      }
    }
    if (layout.pieces) {
      for (final piece in decor.still.skip(1)) {
        final picture = _pictureOf(piece, moment);
        if (picture == null || !_shown(piece, moment, DecorMotion.none)) {
          continue;
        }
        _paintPicture(canvas, piece, picture, DecorPose.rest);
      }
    }
    canvas.restore();
  }

  /// The live pieces, [seconds] after the decor appeared, at [time] of the
  /// device, then the light of that moment over the whole room.
  /// [opaqueUnder] says that no pixel of the frame lets anything through
  /// when this is called — the image of the still pieces was laid there:
  /// the shade of a veil is then laid at less cost, for the same picture
  /// ([veilShadePaint]).
  void paintLive(
    Canvas canvas, {
    required double seconds,
    required DateTime time,
    required DecorMotion motion,
    bool opaqueUnder = false,
  }) {
    final moment = DayMoment.at(time);
    final frame = Offset.zero & layout.frame;
    canvas.save();
    canvas.clipRect(frame);
    _paintLivePieces(canvas, seconds, time, motion, moment);
    _paintLight(canvas, moment, opaqueUnder);
    canvas.restore();
  }

  void _paintLivePieces(
    Canvas canvas,
    double seconds,
    DateTime time,
    DecorMotion motion,
    DayMoment moment,
  ) {
    if (!layout.pieces) return;
    for (final piece in decor.live) {
      if (!_shown(piece, moment, motion)) continue;
      if (piece.clock case final clock?) {
        _paintClock(canvas, piece.anchor, clock, time);
        continue;
      }
      final picture = _pictureOf(piece, moment);
      if (picture == null) continue;
      _paintPicture(
        canvas,
        piece,
        picture,
        piece.move?.poseAt(seconds, motion) ?? DecorPose.rest,
      );
    }
  }

  /// Whether the light of [moment] changes a colour: a veil, or the lamp
  /// lit.
  bool lightsAt(DayMoment moment) {
    final veil = decor.veils[moment];
    final lamp = decor.lamp;
    return veil?.gradient != null ||
        veil?.multiply != null ||
        (lamp != null && lamp.moments.contains(moment) && layout.pieces);
  }

  /// [paintStill], then the light of [moment] over it (Color 1.4): what a
  /// view keeps in one image, under [paintLiveLit]. Opaque, as the image of
  /// the still pieces is.
  void paintStillLit(Canvas canvas, DayMoment moment) {
    paintStill(canvas, moment);
    canvas.save();
    canvas.clipRect(Offset.zero & layout.frame);
    _paintLight(canvas, moment, true);
    canvas.restore();
  }

  /// The live pieces, lit, over the image of [paintStillLit] (Color 1.4):
  /// the picture of [paintLive] over [paintStill], but the light is laid
  /// only where the live pieces are, in a layer of their own, instead of
  /// over the whole frame at every image. It is the same picture: each
  /// step of the light is, pixel by pixel, an affine function of the colour
  /// under it — a colour or a gradient laid over it, a shade that
  /// multiplies it — so the pieces lit apart, laid on the lit room, give
  /// the colours that lighting the whole gives, to the rounding of a level.
  void paintLiveLit(
    Canvas canvas, {
    required double seconds,
    required DateTime time,
    required DecorMotion motion,
  }) {
    final moment = DayMoment.at(time);
    final frame = Offset.zero & layout.frame;
    if (!layout.pieces) return;
    canvas.save();
    canvas.clipRect(frame);
    if (!lightsAt(moment)) {
      _paintLivePieces(canvas, seconds, time, motion, moment);
      canvas.restore();
      return;
    }
    final bounds = _liveBounds(seconds, moment, motion)?.intersect(frame);
    if (bounds == null || bounds.isEmpty) {
      canvas.restore();
      return;
    }
    canvas.saveLayer(bounds, Paint());
    _paintLivePieces(canvas, seconds, time, motion, moment);
    canvas.clipRect(bounds);
    _paintLight(canvas, moment, true, atop: true);
    canvas.restore();
    canvas.restore();
  }

  // Where the live pieces paint [seconds] after the decor appeared, in
  // pixels of the frame, with a margin for the smoothing of their edges;
  // null when none is shown.
  Rect? _liveBounds(double seconds, DayMoment moment, DecorMotion motion) {
    Rect? bounds;
    void add(Rect box) => bounds = bounds?.expandToInclude(box) ?? box;
    for (final piece in decor.live) {
      if (!_shown(piece, moment, motion)) continue;
      final Rect box;
      if (piece.clock case final clock?) {
        final reach =
            math.max(clock.hour.height, clock.minute.height) +
            math.max(clock.hour.width, clock.minute.width) +
            4;
        box = Rect.fromCircle(center: clock.centre, radius: reach);
      } else {
        final picture = _pictureOf(piece, moment);
        if (picture == null) continue;
        final ink = picture.inkIn(piece.at ?? Offset.zero & decor.size);
        final pose = piece.move?.poseAt(seconds, motion) ?? DecorPose.rest;
        final matrix = pose.matrixAbout(
          piece.move?.originX ?? 0,
          piece.move?.originY ?? 0,
        );
        var placed = ink;
        if (matrix != null) {
          final corners = [
            for (final corner in [
              ink.topLeft,
              ink.topRight,
              ink.bottomLeft,
              ink.bottomRight,
            ])
              Offset(
                matrix[0] * corner.dx + matrix[4] * corner.dy + matrix[12],
                matrix[1] * corner.dx + matrix[5] * corner.dy + matrix[13],
              ),
          ];
          placed = Rect.fromLTRB(
            corners.map((corner) => corner.dx).reduce(math.min),
            corners.map((corner) => corner.dy).reduce(math.min),
            corners.map((corner) => corner.dx).reduce(math.max),
            corners.map((corner) => corner.dy).reduce(math.max),
          );
        }
        final clip = piece.clip;
        box = clip == null ? placed : placed.intersect(clip);
        if (box.isEmpty) continue;
      }
      final left = layout.left(piece.anchor);
      final top = layout.top(piece.anchor);
      add(
        Rect.fromLTRB(
          left + box.left * layout.scale,
          top + box.top * layout.scale,
          left + box.right * layout.scale,
          top + box.bottom * layout.scale,
        ).inflate(2),
      );
    }
    return bounds;
  }

  void _paintClock(
    Canvas canvas,
    DecorAnchor anchor,
    DecorClock clock,
    DateTime time,
  ) {
    final hands = clockHands(time);
    _enter(canvas, anchor);
    canvas.translate(clock.centre.dx, clock.centre.dy);
    final ink = Paint()
      ..color = clock.ink
      ..isAntiAlias = true;
    for (final (degrees, hand) in [
      (hands.hour, clock.hour),
      (hands.minute, clock.minute),
    ]) {
      canvas.save();
      canvas.rotate(degrees * math.pi / 180);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-hand.width / 2, -hand.height, hand.width, hand.height),
          const Radius.circular(2),
        ),
        ink,
      );
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 3, Paint()..color = clock.hub);
    canvas.restore();
  }

  /// The beam of the lamp in the frame: from the two ends of the rim of its
  /// shade, outwards, far beyond the frame.
  Path? _beam(DecorLamp lamp) {
    if (!layout.pieces) return null;
    final angle = lamp.angle * math.pi / 180;
    final along = Offset(math.cos(angle), math.sin(angle));
    final across = Offset(-along.dy, along.dx);
    final rim = lamp.pivot + along * lamp.rim;
    final desk = rim + across * lamp.rimHalf;
    final wall = rim - across * lamp.rimHalf;
    final half = lamp.half * math.pi / 180;
    // Farther than any frame is wide, in units of the decor.
    final reach =
        (layout.frame.width + layout.frame.height) / layout.scale + 4000;
    Offset far(Offset from, double direction) =>
        from + Offset(math.cos(direction), math.sin(direction)) * reach;
    final points = [
      desk,
      far(desk, angle + half),
      far(wall, angle - half),
      wall,
    ];
    return Path()..addPolygon([
      for (final point in points) layout.point(point, lamp.anchor),
    ], true);
  }

  // The light of [moment] over the whole frame; or, [atop], only on what a
  // layer of live pieces holds, each of its steps keeping the opacity of
  // the pixel it is laid on ([paintLiveLit]).
  void _paintLight(
    Canvas canvas,
    DayMoment moment,
    bool opaqueUnder, {
    bool atop = false,
  }) {
    final frame = Offset.zero & layout.frame;
    final over = atop ? BlendMode.srcATop : BlendMode.srcOver;
    final lamp = decor.lamp;
    final lit = lamp != null && lamp.moments.contains(moment);
    final beam = lit ? _beam(lamp) : null;
    final veil = decor.veils[moment];
    if (veil != null) {
      final gradient = veil.gradient;
      if (gradient != null) {
        final (degrees, from, to) = gradient;
        final angle = degrees * math.pi / 180;
        // The line of a gradient goes through the middle of the frame,
        // long enough for its ends to reach the corners.
        final direction = Offset(math.sin(angle), -math.cos(angle));
        final half =
            (frame.width * direction.dx.abs() +
                frame.height * direction.dy.abs()) /
            2;
        canvas.drawRect(
          frame,
          Paint()
            ..blendMode = over
            ..shader = ui.Gradient.linear(
              frame.center - direction * half,
              frame.center + direction * half,
              [from, to],
            ),
        );
      }
      final multiply = veil.multiply;
      if (multiply != null) {
        // The shade of the evening and of the night does not fall in the
        // beam of the lamp: there, colours stay bright.
        final shade = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(frame);
        if (beam != null) shade.addPath(beam, Offset.zero);
        // On a layer, modulate multiplies the colours of each pixel and
        // keeps its opacity: the shade of an opaque pixel, partly laid.
        canvas.drawPath(
          shade,
          atop
              ? _modulating(multiply)
              : veilShadePaint(multiply, onOpaque: opaqueUnder),
        );
      }
    }
    if (!lit || beam == null) return;
    final bulb = layout.point(lamp.bulb, lamp.anchor);
    final scale = layout.scale;
    canvas.drawPath(
      beam,
      Paint()
        ..blendMode = over
        ..shader = ui.Gradient.radial(
          bulb,
          280 * scale,
          const [
            Color(0x9efff0b4),
            Color(0x4dffe896),
            Color(0x24ffe28c),
            Color(0x12ffe28c),
          ],
          const [0, 80 / 280, 190 / 280, 1],
        ),
    );
    // The lit bulb: a glow that fades, a golden ring, and the bulb — but
    // for what the shade hides of it: the bulb comes out of the shade, and
    // neither it nor its glow is painted over the shade.
    final radius = lamp.bulbRadius * scale;
    final hooded = lamp.hood.length >= 3;
    if (hooded) {
      canvas.save();
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Rect.fromCircle(center: bulb, radius: radius + 41 * scale))
          ..addPolygon([
            for (final point in lamp.hood) layout.point(point, lamp.anchor),
          ], true),
      );
    }
    void glow(double reach, Color colour) => canvas.drawCircle(
      bulb,
      radius + reach * scale,
      Paint()
        ..blendMode = over
        ..shader = ui.Gradient.radial(
          bulb,
          radius + reach * scale,
          [colour, colour.withValues(alpha: 0)],
          [radius / (radius + reach * scale), 1],
        ),
    );
    glow(40, const Color(0x80ffd66e));
    glow(15, const Color(0xf2ffe082));
    canvas.drawCircle(
      bulb,
      radius + 2 * scale,
      Paint()
        ..blendMode = over
        ..color = const Color(0xfff4b942),
    );
    canvas.drawCircle(
      bulb,
      radius,
      Paint()
        ..blendMode = over
        ..shader = ui.Gradient.radial(
          bulb + Offset(-.2 * radius, -.3 * radius),
          radius * 1.3,
          const [Color(0xffffffff), Color(0xfffff8d6), Color(0xffffe07a)],
          const [0, .42, 1],
        ),
    );
    if (hooded) canvas.restore();
  }

  /// What a child may ask the name of at [position] of the frame: the
  /// smallest named thing there, or null. Nothing is named where the pieces
  /// are not shown.
  /// The named things that this frame shows.
  Iterable<DecorName> get names =>
      decor.names.where((name) => layout.shows(name.anchor));

  DecorName? nameAt(Offset position) {
    for (final name in names) {
      if (layout.place(name.at, name.anchor).inflate(3).contains(position)) {
        return name;
      }
    }
    return null;
  }

  /// The matrix that lays the frame of the decor for [anchor]: for whoever
  /// paints over the decor in its units.
  Float64List matrixFor(DecorAnchor anchor) => Float64List(16)
    ..[0] = layout.scale
    ..[5] = layout.scale
    ..[10] = 1
    ..[12] = layout.left(anchor)
    ..[13] = layout.top(anchor)
    ..[15] = 1;
}

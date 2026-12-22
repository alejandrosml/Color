// SPDX-License-Identifier: MIT
// The stamp artwork lives in the Rust core, which also writes it into SVG
// exports. This file parses the core's catalogue text once and paints the very
// same paths, so the sheet, the PNG export and the SVG export agree.
import 'dart:ui';

import 'language.dart';
import 'own_stamps.dart';
import 'rust_document.dart';

/// How one layer of a stamp is coloured.
enum StampTone { none, primary, dark, light, fixed }

@pragma('vm:prefer-inline')
int _channels(int rgb, int Function(int) map) =>
    (map((rgb >> 16) & 0xff) << 16) |
    (map((rgb >> 8) & 0xff) << 8) |
    map(rgb & 0xff);

/// Exact integer shades, identical to the core: a darker shade keeps 7/10 of
/// each channel, a lighter tint adds 6/10 of its distance to white.
int stampDarkRgb(int rgb) => _channels(rgb, (c) => c * 7 ~/ 10);
int stampLightRgb(int rgb) => _channels(rgb, (c) => c + (255 - c) * 6 ~/ 10);

class StampPaint {
  const StampPaint(this.tone, [this.fixedRgb = 0]);
  final StampTone tone;
  final int fixedRgb;

  /// Whether the chosen colour decides this paint.
  bool get tinted =>
      tone == StampTone.primary ||
      tone == StampTone.dark ||
      tone == StampTone.light;

  /// The opaque colour for a stamp tinted with [rgb], or null for no paint.
  int? resolve(int rgb) => switch (tone) {
    StampTone.none => null,
    StampTone.primary => rgb,
    StampTone.dark => stampDarkRgb(rgb),
    StampTone.light => stampLightRgb(rgb),
    StampTone.fixed => fixedRgb,
  };
}

class StampLayerArt {
  StampLayerArt(this._outlineText, this.fill, this.stroke, this.width);
  final String _outlineText;

  /// On the 100 × 100 design grid. Shared by every object using this stamp:
  /// never modify it, transform the canvas instead. Read when it is first
  /// painted: of a hundred stamps, a drawing shows a few.
  late final Path path = StampCatalog._parsePath(_outlineText);
  final StampPaint fill;
  final StampPaint stroke;
  final double width;

  /// Points along the path, one design unit apart: enough to tell how far a
  /// pointer is from an outline. Computed once, when first asked for.
  late final List<Offset> _outline = [
    for (final metric in path.computeMetrics())
      for (var at = 0.0; at <= metric.length; at += 1)
        ?metric.getTangentForOffset(at)?.position,
  ];

  /// The opaque colour of this layer at [point] of the design grid for a
  /// stamp tinted with [rgb], within [reach] grid units: its outline where
  /// one is drawn there, its inside otherwise; null where it paints nothing.
  int? inkAt(Offset point, int rgb, double reach) {
    final outline = stroke.resolve(rgb);
    if (outline != null) {
      final radius = width / 2 + reach + .5;
      for (final sample in _outline) {
        if ((sample - point).distanceSquared <= radius * radius) {
          return outline;
        }
      }
    }
    final inside = fill.resolve(rgb);
    if (inside != null) {
      if (path.contains(point)) return inside;
      // Within reach of the inside: its nearest edge is sampled above.
      if (reach > 0) {
        for (final sample in _outline) {
          if ((sample - point).distanceSquared <= reach * reach) {
            return inside;
          }
        }
      }
    }
    return null;
  }
}

class StampArt {
  StampArt(this.id, this.key, List<StampLayerArt> layers)
    : layers = List.unmodifiable(layers);
  final int id;
  final String key;
  final List<StampLayerArt> layers;

  /// Whether a child made it (« Mes tampons », own_stamps.dart).
  bool get isOwn => id >= firstOwnStamp;

  /// Whether the chosen colour shows anywhere on this stamp. A stamp painted
  /// in its own colours only, like the rainbow, keeps them: giving it another
  /// colour would change nothing that can be seen.
  late final bool takesColour = layers.any(
    (layer) => layer.fill.tinted || layer.stroke.tinted,
  );

  /// Name shown under the picture and announced to screen readers.
  String get label => isOwn
      ? tr('Mon tampon')
      : (appLanguage.value == AppLanguage.english ? _ownEnglish[key] : null) ??
            tr(
              frenchLabels[key] ?? '${key[0].toUpperCase()}${key.substring(1)}',
            );

  /// The English of a stamp whose French name says something else elsewhere
  /// in the interface: « Soleil » and « Rose » are colours too, « Sunshine »
  /// and « Pink ».
  static const _ownEnglish = {'soleil': 'Sun', 'rose': 'Rose'};

  /// The French names of the stamps, by key; [label] gives them in the
  /// language of the interface.
  static const frenchLabels = {
    'etoile': 'Étoile',
    'coeur': 'Cœur',
    'soleil': 'Soleil',
    'lune': 'Lune',
    'nuage': 'Nuage',
    'fleur': 'Fleur',
    'arbre': 'Arbre',
    'maison': 'Maison',
    'chat': 'Chat',
    'poisson': 'Poisson',
    'papillon': 'Papillon',
    'ballon': 'Ballon',
    'voiture': 'Voiture',
    'bateau': 'Bateau',
    'fusee': 'Fusée',
    'pomme': 'Pomme',
    'sourire': 'Sourire',
    'eclair': 'Éclair',
    'champignon': 'Champignon',
    'couronne': 'Couronne',
    'goutte': 'Goutte',
    'oiseau': 'Oiseau',
    'chien': 'Chien',
    'arcenciel': 'Arc-en-ciel',
    'clown': 'Poisson-clown',
    'tortue': 'Tortue de mer',
    'dauphins': 'Dauphins',
    'pieuvre': 'Pieuvre',
    'crabe': 'Crabe',
    'hippocampe': 'Hippocampe',
    'meduse': 'Méduse',
    'etoiledemer': 'Étoile de mer',
    'poissonpapillon': 'Poisson-papillon',
    'anemone': 'Anémone de mer',
    'ancre': 'Ancre',
    'tresor': 'Coffre au trésor',
    'mercure': 'Mercure',
    'venus': 'Vénus',
    'terre': 'La Terre',
    'pleinelune': 'La Lune',
    'mars': 'Mars',
    'jupiter': 'Jupiter',
    'saturne': 'Saturne',
    'uranus': 'Uranus',
    'neptune': 'Neptune',
    'soucoupe': 'Soucoupe volante',
    'astronaute': 'Astronaute',
    'satellite': 'Satellite',
    'comete': 'Comète',
    'ecureuil': 'Écureuil',
    'herisson': 'Hérisson',
    'rougegorge': 'Rouge-gorge',
    'monarque': 'Papillon monarque',
    'amanite': 'Amanite',
    'coquelicot': 'Coquelicots',
    'marguerite': 'Marguerites',
    'jacinthe': 'Jacinthe des bois',
    'epicea': 'Épicéa',
    'vache': 'Vache',
    'mouton': 'Mouton',
    'coq': 'Coq',
    'poule': 'Poule',
    'canard': 'Canard',
    'hirondelle': 'Hirondelle',
    'tracteur': 'Tracteur',
    'moulin': 'Moulin à vent',
    'ferme': 'Ferme',
    'pommier': 'Pommier',
    'epouvantail': 'Épouvantail',
    'botte': 'Botte de paille',
    'marmotte': 'Marmotte',
    'bouquetin': 'Bouquetin',
    'aigle': 'Aigle',
    'chalet': 'Chalet',
    'telepherique': 'Téléphérique',
    'edelweiss': 'Edelweiss',
    'gentiane': 'Gentiane',
    'elephant': 'Éléphant',
    'girafe': 'Girafe',
    'lion': 'Lion',
    'zebre': 'Zèbre',
    'suricate': 'Suricate',
    'baobab': 'Baobab',
    'acacia': 'Acacia',
    'eiffel': 'Tour Eiffel',
    'arcdetriomphe': 'Arc de triomphe',
    'notredame': 'Notre-Dame',
    'metro': 'Bouche de métro',
    'morris': 'Colonne Morris',
    'wallace': 'Fontaine Wallace',
    'reverbere': 'Réverbère',
    'pigeon': 'Pigeon',
    'immeuble': 'Immeuble',
    'ours': 'Ours en peluche',
    'globe': 'Globe terrestre',
    'cubes': 'Cubes',
    'livres': 'Livres',
    'pinceaux': 'Pot à pinceaux',
    'crayon': 'Crayon',
    'cire': 'Crayons de cire',
    'horloge': 'Horloge',
    'plante': 'Plante verte',
    'lampe': 'Lampe',
    'chatendormi': 'Chat endormi',
    'gommette': 'Gommette',
    'chatassis': 'Chat assis',
    'chiendebout': 'Grand chien',
    'lapin': 'Lapin',
    'cheval': 'Cheval',
    'mesange': 'Mésange',
    'carpe': 'Carpe',
    'machaon': 'Machaon',
    'rose': 'Rose',
    'chene': 'Chêne',
    'cepe': 'Cèpe',
    'pommemure': 'Grosse pomme',
    'voiturette': 'Petite voiture',
    'voilier': 'Voilier',
    'fuseespatiale': 'Fusée spatiale',
    'maisonnette': 'Maison fleurie',
    'montgolfiere': 'Montgolfière',
    'tyrannosaure': 'Tyrannosaure',
    'triceratops': 'Tricératops',
  };

  /// The colour of the artwork at [point] for a stamp tinted with [rgb] and
  /// drawn in [bounds], within [reach] of the pointer: the part painted last
  /// answers first. Null where the stamp paints nothing: there the sheet, or
  /// what lies behind, is what one sees. [point], [bounds] and [reach] are in
  /// the units of the drawing.
  int? inkAt(Offset point, Rect bounds, int rgb, [double reach = 0]) {
    if (bounds.width <= 0 || bounds.height <= 0) return null;
    final local = Offset(
      (point.dx - bounds.left) * 100 / bounds.width,
      (point.dy - bounds.top) * 100 / bounds.height,
    );
    // The grid is not always scaled alike on both axes: take the tighter.
    final localReach =
        reach *
        100 /
        (bounds.width > bounds.height ? bounds.width : bounds.height);
    // First what is painted at the very point; only then what is near it. A
    // small part painted last must not answer for the large one under the
    // pointer just because it is within reach.
    for (final within in [0.0, if (localReach > 0) localReach]) {
      for (final layer in layers.reversed) {
        final colour = layer.inkAt(local, rgb, within);
        if (colour != null) return colour;
      }
    }
    return null;
  }

  /// Paints the stamp, tinted with [rgb], into [bounds] of the current canvas.
  void paint(Canvas canvas, Rect bounds, int rgb) {
    canvas.save();
    canvas.translate(bounds.left, bounds.top);
    canvas.scale(bounds.width / 100, bounds.height / 100);
    for (final layer in layers) {
      final fill = layer.fill.resolve(rgb);
      if (fill != null) {
        canvas.drawPath(
          layer.path,
          Paint()
            ..color = Color(0xff000000 | fill)
            ..isAntiAlias = true,
        );
      }
      final stroke = layer.stroke.resolve(rgb);
      if (stroke != null) {
        canvas.drawPath(
          layer.path,
          Paint()
            ..color = Color(0xff000000 | stroke)
            ..isAntiAlias = true
            ..style = PaintingStyle.stroke
            ..strokeWidth = layer.width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
    }
    canvas.restore();
  }
}

/// The stamps as they are offered (Color 1.5): those that take the colour in
/// hand, then those of each universe, which keep their own.
enum StampTheme {
  /// Those that the child made of its own drawings: the only ones that are
  /// not of the catalogue. Its button shows the latest one.
  mine('Mes tampons', '', []),

  /// In the order they are offered: the signs, then what looks like the real
  /// thing, then the simple drawings of the first Color.
  yours('De ta couleur', 'etoile', [
    'etoile',
    'coeur',
    'soleil',
    'lune',
    'nuage',
    'chatassis',
    'chiendebout',
    'lapin',
    'cheval',
    'mesange',
    'carpe',
    'machaon',
    'rose',
    'chene',
    'cepe',
    'pommemure',
    'voiturette',
    'voilier',
    'fuseespatiale',
    'maisonnette',
    'montgolfiere',
    'tyrannosaure',
    'triceratops',
    'arcenciel',
    'eclair',
    'goutte',
    'couronne',
    'sourire',
  ]),
  sea('La mer', 'clown', [
    'clown',
    'tortue',
    'dauphins',
    'pieuvre',
    'crabe',
    'hippocampe',
    'meduse',
    'etoiledemer',
    'poissonpapillon',
    'anemone',
    'ancre',
    'tresor',
  ]),
  space('L’espace', 'saturne', [
    'mercure',
    'venus',
    'terre',
    'pleinelune',
    'mars',
    'jupiter',
    'saturne',
    'uranus',
    'neptune',
    'soucoupe',
    'astronaute',
    'satellite',
    'comete',
  ]),
  forest('La forêt', 'ecureuil', [
    'ecureuil',
    'herisson',
    'rougegorge',
    'monarque',
    'amanite',
    'coquelicot',
    'marguerite',
    'jacinthe',
    'epicea',
  ]),
  country('La campagne', 'vache', [
    'vache',
    'mouton',
    'coq',
    'poule',
    'canard',
    'hirondelle',
    'tracteur',
    'moulin',
    'ferme',
    'pommier',
    'epouvantail',
    'botte',
  ]),
  mountain('La montagne', 'marmotte', [
    'marmotte',
    'bouquetin',
    'aigle',
    'chalet',
    'telepherique',
    'edelweiss',
    'gentiane',
  ]),
  savanna('La savane', 'elephant', [
    'elephant',
    'girafe',
    'lion',
    'zebre',
    'suricate',
    'baobab',
    'acacia',
  ]),
  town('La ville', 'eiffel', [
    'eiffel',
    'arcdetriomphe',
    'notredame',
    'metro',
    'morris',
    'wallace',
    'reverbere',
    'pigeon',
    'immeuble',
  ]),
  home('La maison', 'ours', [
    'ours',
    'globe',
    'cubes',
    'livres',
    'pinceaux',
    'crayon',
    'cire',
    'horloge',
    'plante',
    'lampe',
    'chatendormi',
    'gommette',
  ]);

  const StampTheme(this.frenchLabel, this.cover, this._keys);
  final String frenchLabel;
  String get label => tr(frenchLabel);

  /// The stamp that stands for the theme on its button.
  final String cover;
  final List<String> _keys;

  /// The stamps of this theme in [catalog]: that of the chosen colour has
  /// every stamp that no other one names, so that none is ever out of reach.
  /// [own]: those of the child.
  List<StampArt> of(StampCatalog catalog, [OwnStamps? own]) {
    if (this == mine) {
      return [
        for (final stamp in own?.stamps ?? const <OwnStamp>[])
          ?catalog[stamp.number],
      ];
    }
    if (this != yours) {
      return [
        for (final stamp in catalog.stamps)
          if (_keys.contains(stamp.key)) stamp,
      ];
    }
    final byKey = {for (final stamp in catalog.stamps) stamp.key: stamp};
    final named = {for (final theme in values) ...theme._keys};
    return [
      for (final key in _keys) ?byKey[key],
      for (final stamp in catalog.stamps)
        if (!named.contains(stamp.key)) stamp,
    ];
  }

  /// The theme where [stamp] is found.
  static StampTheme holding(StampArt? stamp) => stamp == null
      ? yours
      : stamp.isOwn
      ? mine
      : values.firstWhere(
          (theme) => theme._keys.contains(stamp.key),
          orElse: () => yours,
        );
}

/// The catalogue of this process, read from the core on first use.
class StampCatalog {
  StampCatalog(List<StampArt> stamps) : stamps = List.unmodifiable(stamps);

  /// Parses `id|key|fill,stroke,width,path;…` lines in identifier order.
  factory StampCatalog.parse(String text) {
    final stamps = <StampArt>[];
    for (final line in text.split('\n')) {
      if (line.isEmpty) continue;
      final fields = line.split('|');
      if (fields.length != 3 || int.tryParse(fields[0]) != stamps.length) {
        throw const FormatException('Catalogue de tampons illisible.');
      }
      if (fields[1].isEmpty) {
        throw const FormatException('Catalogue de tampons illisible.');
      }
      stamps.add(StampArt(stamps.length, fields[1], _parseLayers(fields[2])));
    }
    if (stamps.isEmpty) {
      throw const FormatException('Catalogue de tampons vide.');
    }
    return StampCatalog(stamps);
  }

  final List<StampArt> stamps;
  static StampCatalog? _instance;

  /// One catalogue per isolate; only the interface isolate paints stamps.
  static StampCatalog get instance =>
      _instance ??= StampCatalog.parse(RustDocument.readStampCatalog());

  // `fill,stroke,width,path;…`
  static List<StampLayerArt> _parseLayers(String text) => [
    for (final description in text.split(';')) _parseLayer(description),
  ];

  static StampLayerArt _parseLayer(String description) {
    final parts = description.split(',');
    final width = parts.length == 4 ? double.tryParse(parts[2]) : null;
    if (width == null || !width.isFinite || width < 0 || width > 24) {
      throw const FormatException('Catalogue de tampons illisible.');
    }
    return StampLayerArt(
      parts[3],
      _parsePaint(parts[0]),
      _parsePaint(parts[1]),
      width,
    );
  }

  // Those of the child that were asked for, by number.
  final _own = <int, StampArt?>{};

  // Its paths are read at once: a drawing kept in a file that was damaged
  // gives no stamp, rather than a sheet that cannot be painted.
  static StampArt? _parseOwn(int id) {
    final drawing = ownStampDrawing(id);
    if (drawing == null) return null;
    try {
      final layers = _parseLayers(drawing);
      for (final layer in layers) {
        layer.path;
      }
      return StampArt(id, 'mien-${id - firstOwnStamp + 1}', layers);
    } on FormatException {
      return null;
    }
  }

  /// A stamp of the catalogue, or one of the child ([OwnStamps]); null for
  /// an identifier that is neither.
  StampArt? operator [](int id) => id >= 0 && id < stamps.length
      ? stamps[id]
      : id < firstOwnStamp || ownStampDrawing(id) == null
      ? null
      : _own.putIfAbsent(id, () => _parseOwn(id));

  static StampPaint _parsePaint(String code) {
    switch (code) {
      case '-':
        return const StampPaint(StampTone.none);
      case 'P':
        return const StampPaint(StampTone.primary);
      case 'D':
        return const StampPaint(StampTone.dark);
      case 'L':
        return const StampPaint(StampTone.light);
    }
    final rgb = code.length == 7 && code.startsWith('#')
        ? int.tryParse(code.substring(1), radix: 16)
        : null;
    if (rgb == null) {
      throw const FormatException('Couleur de tampon illisible.');
    }
    return StampPaint(StampTone.fixed, rgb);
  }

  // Absolute M, L, C, Q and Z commands; numbers separated by single spaces.
  static Path _parsePath(String data) {
    final tokens = data.split(' ');
    final path = Path();
    var index = 0;
    double next() {
      final value = index < tokens.length
          ? double.tryParse(tokens[index++])
          : null;
      if (value == null || !value.isFinite) {
        throw const FormatException('Tracé de tampon illisible.');
      }
      return value;
    }

    while (index < tokens.length) {
      switch (tokens[index++]) {
        case 'M':
          path.moveTo(next(), next());
        case 'L':
          path.lineTo(next(), next());
        case 'Q':
          path.quadraticBezierTo(next(), next(), next(), next());
        case 'C':
          path.cubicTo(next(), next(), next(), next(), next(), next());
        case 'Z':
          path.close();
        default:
          throw const FormatException('Tracé de tampon illisible.');
      }
    }
    return path;
  }
}

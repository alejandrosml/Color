// SPDX-License-Identifier: MIT
// The universes of the studio (Color 1.2): each one dresses the whole
// workshop — its colours, the shape of its buttons, the decor around the
// sheet. The sheet stays white, the tools keep their place and their
// pictures, « Enregistrer » stays golden: what a child relies on does not
// move. The child chooses with the button « Univers »; an adult may fix one
// in the options.
//
// A tablet and a telephone show no decor around the sheet, which takes the
// whole screen there: the child looks at the decor on the whole screen
// instead, with the button « Regarder » (decor_gaze.dart) — as on a
// computer, where both are offered.
//
// The core holds them (src/universes.rs): for each one a description in
// JSON and the pictures of its decor. Nothing here knows the studio: a
// universe is a look and a decor, which another application built on Color
// can wear as well.
import 'dart:convert';

import 'package:flutter/widgets.dart';

import 'decor.dart';
import 'language.dart';
import 'platform_words.dart';
import 'rust_document.dart';
import 'studio_colors.dart';

/// One universe: its name, what it looks like, and its decor.
class Universe {
  Universe({
    required this.key,
    required this.frenchName,
    required this.frenchAbout,
    this.look = StudioLook.classic,
    this.decor,
  });

  /// The name written in the options file; never translated or changed.
  final String key;
  final String frenchName;
  final String frenchAbout;
  String get name => tr(frenchName);

  /// One line under its name, where the child chooses.
  String get about => tr(frenchAbout);
  final StudioLook look;

  /// What is drawn around the sheet; null for a universe without a decor.
  final Decor? decor;

  /// The universe of a studio whose core has none: Color as it was before
  /// it had universes.
  static final plain = Universe(
    key: 'classique',
    frenchName: 'Classique',
    frenchAbout: 'L’atelier de toujours.',
  );

  /// The universe one text of the core describes — a « U » line, an « M »
  /// line, then its pictures — or null when it cannot be read. Given
  /// [readPictures], its pictures are what that gives, asked for at their
  /// first use (Color 1.4): [text] may then be its first two lines alone.
  static Universe? parse(String text, {String Function()? readPictures}) {
    final first = text.indexOf('\n');
    if (first < 0 || !text.startsWith('U ')) return null;
    final second = text.indexOf('\n', first + 1);
    if (second < 0 || !text.startsWith('M ', first + 1)) return null;
    final key = text.substring(2, first);
    final Object? json;
    try {
      json = jsonDecode(text.substring(first + 3, second));
    } on FormatException {
      return null;
    }
    if (json is! Map || json['key'] != key || key.isEmpty) return null;
    final name = json['name'];
    final about = json['about'];
    if (name is! String || name.isEmpty) return null;
    return Universe(
      key: key,
      frenchName: name,
      frenchAbout: about is String ? about : '',
      look: StudioLook.fromJson(json['look']),
      decor: Decor.fromJson(
        json['decor'],
        pictures: readPictures == null ? text.substring(second + 1) : '',
        readPictures: readPictures,
      ),
    );
  }
}

/// The universes of this Color, in the order the child is shown them.
///
/// Those of the core are read one by one, when they are first asked for
/// (Color 1.4): Color starts with the first two lines of each one, and
/// reads the description of the universe it wears, then its pictures when
/// its decor is painted. The others are read when the child chooses.
class UniverseCatalog {
  /// The catalogue of these [universes]; [Universe.plain] alone for none.
  UniverseCatalog(List<Universe> universes)
    : _entries = [
        for (final universe in universes.isEmpty ? [Universe.plain] : universes)
          _Entry.read(universe),
      ];

  /// The catalogue of the universes whose first two lines are [heads], one
  /// universe after the other: universe number n is read whole with
  /// [readUniverse] (n), for its pictures, when they are first used.
  UniverseCatalog.fromHeads(
    String heads,
    String? Function(int index) readUniverse,
  ) : _entries = _entriesOf(heads, readUniverse);

  static List<_Entry> _entriesOf(
    String heads,
    String? Function(int index) readUniverse,
  ) {
    final entries = <_Entry>[];
    final lines = const LineSplitter().convert(heads);
    for (var at = 0; at < lines.length; at++) {
      final line = lines[at];
      if (!line.startsWith('U ')) continue;
      final index = entries.length;
      final next = at + 1 < lines.length ? lines[at + 1] : '';
      entries.add(
        _Entry.head(
          line.substring(2),
          next.startsWith('M ') ? '$line\n$next\n' : '$line\n',
          () => _picturesOf(readUniverse(index)),
        ),
      );
    }
    return entries;
  }

  // What follows the first two lines of [text]: the pictures of a universe.
  static String _picturesOf(String? text) {
    if (text == null) return '';
    final first = text.indexOf('\n');
    final second = first < 0 ? -1 : text.indexOf('\n', first + 1);
    return second < 0 ? '' : text.substring(second + 1);
  }

  final List<_Entry> _entries;

  /// The universes that can be read, in their order, each read when the
  /// one before it was not enough: a universe that cannot be read is left
  /// out alone, and so is one whose key an earlier one has. [Universe.plain]
  /// alone when none can be read.
  Iterable<Universe> get _kept sync* {
    final keys = <String>{};
    for (final entry in _entries) {
      final universe = entry.universe;
      if (universe != null && keys.add(universe.key)) yield universe;
    }
    if (keys.isEmpty) yield Universe.plain;
  }

  /// Never empty: a core without universes gives [Universe.plain] alone.
  /// Reads every universe.
  late final List<Universe> universes = List.unmodifiable(_kept);

  /// Whether there is more than one to choose from, known without reading
  /// any of them.
  bool get hasChoice => {for (final entry in _entries) entry.key}.length > 1;

  static UniverseCatalog? _instance;

  /// The catalogue of this process, read from the core on first use. A
  /// universe that cannot be read is left out alone.
  static UniverseCatalog get instance => _instance ??= _read();

  static UniverseCatalog _read() {
    try {
      final heads = RustDocument.readUniverseHeads();
      if (heads != null) {
        return UniverseCatalog.fromHeads(heads, RustDocument.readUniverse);
      }
    } catch (_) {
      // Without the library, or with one that has no universes: the
      // studio of before.
    }
    return UniverseCatalog(const []);
  }

  /// For tests: the catalogue this process uses from now on; null reads the
  /// core again on next use.
  @visibleForTesting
  static void debugUse(UniverseCatalog? catalog) => _instance = catalog;

  /// The universe an adult or a child chose; that of the device for a key
  /// that names none — another version of Color wrote it, or nobody chose
  /// yet. Reads only the universes of that key, or those of [ofDevice].
  Universe named(String? key) {
    for (final entry in _entries) {
      if (entry.key != key) continue;
      // The first of that key that can be read: an earlier one of another
      // key does not hide it.
      final universe = entry.universe;
      if (universe != null) return universe;
    }
    return ofDevice;
  }

  /// The universe of a studio that was told none (the owner, 12 November
  /// 2026). On a computer, the first one that has a decor: the desk by the
  /// window. On a tablet or a telephone, where no decor is shown around
  /// the sheet, the first one without a decor: « Classique », the workshop
  /// as it always was. The first one of all where there is no such one.
  Universe get ofDevice => _kept.firstWhere(
    (universe) => (universe.decor == null) == touchFirst,
    orElse: () => first,
  );

  /// The first universe, in the order the child is shown them.
  Universe get first => _kept.first;
}

/// One universe of a catalogue: read already, or its first two lines,
/// read at the first demand.
class _Entry {
  _Entry.read(Universe this._universe)
    : key = _universe.key,
      _head = null,
      _pictures = null;

  _Entry.head(this.key, String head, String Function() pictures)
    : _head = head,
      _pictures = pictures;

  /// The key its « U » line gives.
  final String key;
  String? _head;
  final String Function()? _pictures;
  Universe? _universe;

  /// The universe, or null when it cannot be read.
  Universe? get universe {
    final head = _head;
    if (head != null) {
      _head = null;
      _universe = Universe.parse(head, readPictures: _pictures);
    }
    return _universe;
  }
}

/// The universe the studio wears: the companion puts on its hat.
Universe? wornUniverse;

/// Dresses the studio in [universe]: its look becomes that of the moment,
/// and everything that is shown is built and painted again — also what was
/// built once and for all, which would otherwise keep the colours it was
/// built with. The state of every part, the drawing first, is kept.
void wearUniverse(Universe universe) {
  wornUniverse = universe;
  if (identical(studioLook.value, universe.look)) return;
  studioLook.value = universe.look;
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return;
  void build(Element element) {
    element.markNeedsBuild();
    element.visitChildren(build);
  }

  void paint(RenderObject object) {
    object.markNeedsPaint();
    object.visitChildren(paint);
  }

  root.visitChildren(build);
  // What is built again may keep a painter that says nothing changed: the
  // colours did. Everything that is shown is painted again with them, in
  // the frame that builds it again.
  final view = root.renderObject;
  if (view != null) paint(view);
  WidgetsBinding.instance.scheduleFrame();
}

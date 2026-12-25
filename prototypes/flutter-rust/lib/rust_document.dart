// SPDX-License-Identifier: MIT
// The mutable document belongs to one isolate. Asynchronous export lends only
// a separate immutable snapshot to a worker, with an explicit bounded lifetime.
import 'dart:collection';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'file_operation_cleanup_exception.dart';
import 'object_look.dart';
import 'bounded_project_reader.dart';
import 'borrowed_isolate_job.dart';
import 'stamp_drawings.dart';

export 'object_look.dart';

part 'core_bindings.dart';
part 'document_data.dart';
part 'document_jobs.dart';

/// The points of an element as the core keeps them: x then y of each point,
/// in single precision, one after the other in [coordinates]. Eight bytes a
/// point where a [DocumentPoint] takes 32 to 40, and one object for the
/// garbage collector where a list of points has one per point; copied from
/// the core in one block (D-01 of the retrospective of October 2026: a
/// million points were 126.6 ms to convert, and up to 32 MB more).
///
/// Loops over every point read [coordinates]. The rest of the code indexes
/// this as a list of points, each one made when it is asked for. Never
/// changed once made: its [coordinates] must not be written.
final class DocumentPoints extends ListBase<DocumentPoint> {
  DocumentPoints._(this.coordinates);

  /// The points of [points], kept in single precision, as the core keeps
  /// them and as a path draws them: the same list when it already is one.
  factory DocumentPoints.of(List<DocumentPoint> points) {
    if (points is DocumentPoints) return points;
    final coordinates = Float32List(points.length * 2);
    for (var index = 0; index < points.length; index++) {
      final point = points[index];
      coordinates[2 * index] = point.x;
      coordinates[2 * index + 1] = point.y;
    }
    return DocumentPoints._(coordinates);
  }

  /// [coordinates] themselves, x then y of each point, an even number of
  /// them; the caller gives up any other use of the list.
  factory DocumentPoints.adopt(Float32List coordinates) {
    if (coordinates.length.isOdd) {
      throw ArgumentError('Des coordonnées vont par deux.');
    }
    return DocumentPoints._(coordinates);
  }

  /// x then y of each point, in order.
  final Float32List coordinates;

  @override
  int get length => coordinates.length >> 1;

  @override
  set length(int value) =>
      throw UnsupportedError('Les points d’un élément ne changent pas.');

  @override
  DocumentPoint operator [](int index) {
    RangeError.checkValidIndex(index, this);
    return DocumentPoint(coordinates[2 * index], coordinates[2 * index + 1]);
  }

  @override
  void operator []=(int index, DocumentPoint value) =>
      throw UnsupportedError('Les points d’un élément ne changent pas.');
}

/// Owns exactly one Rust document. Do not share its handle or use it concurrently.
/// No native pointer escapes this wrapper; all returned data is copied into Dart.
class RustDocument {
  /// Validates a bounded v1 to v5 file and owns a NEW document on success. The
  /// caller keeps its current document untouched until it chooses to replace
  /// it. For a project with an image the caller must also decode the
  /// background before adoption: native PNG validation checks structure and
  /// CRCs, not compressed pixels. A file of a later format than this program
  /// knows is refused with a [NewerProjectException].
  factory RustDocument.fromProject(Uint8List bytes, {String? libraryPath}) {
    if (bytes.length < 36 || bytes.length > maxProjectBytes) {
      throw const FormatException('La taille de ce projet Color est invalide.');
    }
    final path = libraryPath ?? defaultLibraryPath;
    final bindings = _Bindings(openCoreLibrary(path), path);
    Pointer<Uint8> buffer = nullptr;
    Pointer<_EpDocument> handle = nullptr;
    final status = calloc<Int32>();
    try {
      buffer = calloc<Uint8>(bytes.length);
      buffer.asTypedList(bytes.length).setAll(0, bytes);
      handle = bindings.fromProject(buffer, bytes.length, status);
      if (handle == nullptr) {
        if (status.value == -2) {
          throw const RustCoreException('l’ouverture du projet', -2);
        }
        throw _projectRefusal(bytes);
      }
    } finally {
      calloc.free(status);
      calloc.free(buffer);
    }
    // Exactly one snapshot after the complete native import, never one per
    // imported stroke. Any failure releases this candidate, not the old doc.
    final document = RustDocument._(
      bindings,
      handle,
      bindings.width(handle),
      bindings.height(handle),
    );
    try {
      if (document.width < 1 ||
          document.width > 16384 ||
          document.height < 1 ||
          document.height > 16384) {
        throw StateError(
          'Dimensions du projet incompatibles avec le contrat C.',
        );
      }
      document._refresh();
      return document;
    } catch (_) {
      document.dispose();
      rethrow;
    }
  }

  /// What can be saved of a version 6 file whose final check fails (Color
  /// 1.1): the layers whose blocks are intact, the damaged ones empty, the
  /// image left out if it was damaged. Null when nothing can be saved or the
  /// file is not damaged; the image, if kept, is the caller's to decode, as
  /// for [RustDocument.fromProject].
  static DamagedProjectRescue? fromDamagedProject(
    Uint8List bytes, {
    String? libraryPath,
  }) {
    if (bytes.length < 36 || bytes.length > maxProjectBytes) return null;
    final path = libraryPath ?? defaultLibraryPath;
    final bindings = _Bindings(openCoreLibrary(path), path);
    final buffer = calloc<Uint8>(bytes.length);
    final lost = calloc<Uint32>();
    final status = calloc<Int32>();
    Pointer<_EpDocument> handle = nullptr;
    try {
      buffer.asTypedList(bytes.length).setAll(0, bytes);
      handle = bindings.fromDamagedProject(buffer, bytes.length, lost, status);
      if (handle == nullptr) {
        if (status.value == -2) {
          throw const RustCoreException('le sauvetage du projet', -2);
        }
        return null;
      }
      final lostBits = lost.value;
      final document = RustDocument._(
        bindings,
        handle,
        bindings.width(handle),
        bindings.height(handle),
      );
      handle = nullptr;
      try {
        document._refresh();
      } catch (_) {
        document.dispose();
        rethrow;
      }
      return DamagedProjectRescue(
        document,
        lostLayers: lostBits & 0xffff,
        lostImage: lostBits & 0x10000 != 0,
      );
    } finally {
      calloc.free(status);
      calloc.free(lost);
      calloc.free(buffer);
    }
  }

  /// Reads, validates and fills a private candidate off the calling isolate.
  /// The caller still must decode the transferred PNG before UI adoption.
  /// Owns the native allocation through worker exit, without any finalizer.
  static Future<PreparedProject> loadProjectFile(
    String projectPath, {
    String? libraryPath,
  }) =>
      _loadPreparedProject(projectPath: projectPath, libraryPath: libraryPath);

  /// Detached in-memory input, mainly for injected file providers/tests. Creating
  /// the transferable is an O(bytes) copy on this caller; real files must use
  /// loadProjectFile, whose reader allocates and copies only in its worker.
  static Future<PreparedProject> loadProjectBytes(
    Uint8List bytes, {
    String? libraryPath,
  }) {
    if (bytes.length < 36 || bytes.length > maxProjectBytes) {
      throw const FormatException('La taille de ce projet Color est invalide.');
    }
    final input = TransferableTypedData.fromList([bytes]);
    return _loadPreparedProject(input: input, libraryPath: libraryPath);
  }

  static Future<PreparedProject> _loadPreparedProject({
    String? projectPath,
    TransferableTypedData? input,
    String? libraryPath,
  }) async {
    final path = libraryPath ?? defaultLibraryPath;
    final bindings = _Bindings(openCoreLibrary(path), path);
    var candidate = bindings.create(1, 1);
    if (candidate == nullptr) {
      throw const RustCoreException('la préparation de l’ouverture', -2);
    }
    try {
      final loaded =
          await runBorrowedIsolate<_ProjectLoadRequest, _ProjectLoadResult>(
            _projectLoadWorker,
            _ProjectLoadRequest(path, candidate.address, projectPath, input),
            debugName: 'Color project loading',
          );
      // The worker has exited. This parent owns the same allocation throughout.
      if (loaded.width < 1 ||
          loaded.width > 16384 ||
          loaded.height < 1 ||
          loaded.height > 16384 ||
          loaded.width != bindings.width(candidate) ||
          loaded.height != bindings.height(candidate)) {
        throw StateError(
          'Dimensions du projet incompatibles avec le contrat C.',
        );
      }
      final document = RustDocument._(
        bindings,
        candidate,
        loaded.width,
        loaded.height,
      );
      document._installCache(loaded.cache);
      document._backgroundInfo = loaded.backgroundInfo;
      document._backgroundInfoLoaded = true;
      final prepared = PreparedProject._(document, loaded.background);
      candidate =
          nullptr; // Ownership has moved only within this parent isolate.
      return prepared;
    } finally {
      // Includes worker errors, unsendable results and wrapper-construction errors.
      if (candidate != nullptr) bindings.free(candidate);
    }
  }

  /// Owns a new document whose immutable background is a canonical sRGB PNG.
  /// The caller must normalize and successfully decode the PNG first. Native
  /// validation checks bounded structure/CRCs, never decompresses pixels and
  /// cannot establish that an untagged image was actually converted to sRGB.
  factory RustDocument.fromBackgroundPng(
    Uint8List bytes, {
    String? libraryPath,
  }) {
    if (bytes.length < 57 || bytes.length > maxBackgroundBytes) {
      throw const FormatException('La taille de cette image est invalide.');
    }
    final path = libraryPath ?? defaultLibraryPath;
    final bindings = _Bindings(openCoreLibrary(path), path);
    Pointer<Uint8> buffer = nullptr;
    Pointer<_EpDocument> handle = nullptr;
    final status = calloc<Int32>();
    try {
      buffer = calloc<Uint8>(bytes.length);
      buffer.asTypedList(bytes.length).setAll(0, bytes);
      handle = bindings.fromBackgroundPng(buffer, bytes.length, status);
      if (handle == nullptr) {
        if (status.value == -2) {
          throw const RustCoreException('l’importation de l’image', -2);
        }
        throw const FormatException(
          'Cette image PNG ne respecte pas le format normalisé de Color.',
        );
      }
    } finally {
      calloc.free(status);
      calloc.free(buffer);
    }
    final document = RustDocument._(
      bindings,
      handle,
      bindings.width(handle),
      bindings.height(handle),
    );
    try {
      if (document.backgroundInfo == null) {
        throw StateError('Le cœur n’a pas conservé le fond du document.');
      }
      document._refresh();
      return document;
    } catch (_) {
      document.dispose();
      rethrow;
    }
  }

  /// Owns a NEW document made of the colouring page [id] of the core, on the
  /// sheet of the page: under the layer where the child draws, which is
  /// active and empty, a locked layer holds the zones of the page; above it,
  /// another holds its lines. Nothing of the page is in the history: the
  /// document starts without a step to undo, and no undo takes the page
  /// away. The identifiers are those of [readPageCatalog], valid for this
  /// library only.
  factory RustDocument.fromPage(int id, {String? libraryPath}) {
    // The identifier is a 32-bit parameter: a larger number must not reach
    // it, which would silently keep its low bits.
    if (id < 0 || id > 0xffffffff) {
      throw ArgumentError('Page à colorier inconnue.');
    }
    final path = libraryPath ?? defaultLibraryPath;
    final bindings = _Bindings(openCoreLibrary(path), path);
    final handle = bindings.fromPage(id);
    if (handle == nullptr) {
      // An unknown page or a memory exhausted: the core says no more.
      throw StateError(
        'Le cœur ne peut pas préparer cette page à colorier : page inconnue '
        'ou mémoire insuffisante.',
      );
    }
    final document = RustDocument._(
      bindings,
      handle,
      bindings.width(handle),
      bindings.height(handle),
    );
    try {
      if (document.width < 1 ||
          document.width > 16384 ||
          document.height < 1 ||
          document.height > 16384) {
        throw StateError(
          'Dimensions de la page incompatibles avec le contrat C.',
        );
      }
      document._refresh();
      return document;
    } catch (_) {
      document.dispose();
      rethrow;
    }
  }

  /// A new sheet of a paper that helps (Color 1.5): of colour [paperRgb],
  /// with [pattern] printed on it, as the core numbers them (see
  /// sheet_paper.dart), on a locked layer under the drawing. Nothing is in
  /// the history: no undo takes the pattern or the colour away.
  factory RustDocument.onPaper({
    required int width,
    required int height,
    required int paperRgb,
    required int pattern,
    String? libraryPath,
  }) {
    if (width < 1 || width > 2400 || height < 1 || height > 2400) {
      throw ArgumentError('Dimensions de document hors limites.');
    }
    final path = libraryPath ?? defaultLibraryPath;
    final bindings = _Bindings(openCoreLibrary(path), path);
    final handle = bindings.onPaper(width, height, paperRgb, pattern);
    if (handle == nullptr) {
      throw StateError('Le cœur Rust ne peut pas créer le document.');
    }
    final document = RustDocument._(bindings, handle, width, height);
    try {
      document._refresh();
      return document;
    } catch (_) {
      document.dispose();
      rethrow;
    }
  }

  /// The colouring page of a drawing (Color 1.5): a new document whose locked
  /// lines are those that [pixels] shows — [width] × [height] pixels of a
  /// sheet of [sheetWidth] × [sheetHeight] units, four bytes each, red, green
  /// and blue first, on a paper of colour [paperRgb]. Null when the picture
  /// shows nothing to draw a line around; [PictureTooBusy] when it holds too
  /// much for a page, as a photograph does. The core looks at the picture
  /// apart from the interface, which goes on drawing its frames.
  static Future<RustDocument?> fromPicture(
    Uint8List pixels, {
    required int width,
    required int height,
    required int sheetWidth,
    required int sheetHeight,
    required int paperRgb,
    String? libraryPath,
  }) async {
    if (width < 1 ||
        height < 1 ||
        width > 4096 ||
        height > 4096 ||
        pixels.length != width * height * 4) {
      throw ArgumentError('Image invalide.');
    }
    final path = libraryPath ?? defaultLibraryPath;
    final input = TransferableTypedData.fromList([pixels]);
    // The document made there is this isolate's as soon as its address is:
    // the core keeps nothing that belongs to a thread.
    final (address, status) = await Isolate.run(() {
      final bindings = _Bindings(openCoreLibrary(path), path);
      final bytes = input.materialize().asUint8List();
      final native = calloc<Uint8>(bytes.length);
      final status = calloc<Int32>();
      try {
        native.asTypedList(bytes.length).setAll(0, bytes);
        final handle = bindings.fromPicture(
          native,
          width,
          height,
          sheetWidth,
          sheetHeight,
          paperRgb,
          status,
        );
        return (handle.address, status.value);
      } finally {
        calloc.free(status);
        calloc.free(native);
      }
    });
    if (address == 0) {
      return switch (status) {
        1 => null,
        -1 => throw const PictureTooBusy(),
        _ => throw RustCoreException('la page à colorier', status),
      };
    }
    final bindings = _Bindings(openCoreLibrary(path), path);
    final document = RustDocument._(
      bindings,
      Pointer<_EpDocument>.fromAddress(address),
      sheetWidth,
      sheetHeight,
    );
    try {
      document._refresh();
      return document;
    } catch (_) {
      document.dispose();
      rethrow;
    }
  }

  /// The drawing of a stamp made of a picture (Color 1.5), in the words of
  /// [readStampCatalog]: [pixels] is width × height × 4 bytes, not multiplied
  /// by their opacity, clear where nothing is drawn. Null when nothing is;
  /// [PictureTooBusy] when there is too much. What is not wholly opaque is
  /// seen over [paperRgb]. The core works apart from the interface.
  static Future<String?> stampFromPicture(
    Uint8List pixels, {
    required int width,
    required int height,
    int paperRgb = 0xffffff,
    String? libraryPath,
  }) async {
    if (width < 8 ||
        height < 8 ||
        width > 2048 ||
        height > 2048 ||
        pixels.length != width * height * 4) {
      throw ArgumentError('Image invalide.');
    }
    final path = libraryPath ?? defaultLibraryPath;
    final input = TransferableTypedData.fromList([pixels]);
    final (drawing, status) = await Isolate.run(() {
      final bindings = _Bindings(openCoreLibrary(path), path);
      final bytes = input.materialize().asUint8List();
      final native = calloc<Uint8>(bytes.length);
      final status = calloc<Int32>();
      Pointer<Utf8> text = nullptr;
      try {
        final seen = native.asTypedList(bytes.length)..setAll(0, bytes);
        for (var at = 0; at < seen.length; at += 4) {
          final opacity = seen[at + 3];
          if (opacity == 0 || opacity == 255) continue;
          for (var c = 0; c < 3; c++) {
            final paper = (paperRgb >> (16 - 8 * c)) & 0xff;
            seen[at + c] =
                (seen[at + c] * opacity + paper * (255 - opacity)) ~/ 255;
          }
        }
        text = bindings.stampFromPicture(native, width, height, status);
        return (text == nullptr ? null : text.toDartString(), status.value);
      } finally {
        if (text != nullptr) bindings.freeString(text);
        calloc.free(status);
        calloc.free(native);
      }
    });
    if (drawing != null) return drawing;
    return switch (status) {
      1 => null,
      -1 => throw const PictureTooBusy(),
      _ => throw RustCoreException('ce tampon', status),
    };
  }

  factory RustDocument({
    String? libraryPath,
    int width = 1200,
    int height = 800,
  }) {
    if (width < 1 || width > 16384 || height < 1 || height > 16384) {
      throw ArgumentError('Dimensions de document hors limites.');
    }
    final path = libraryPath ?? defaultLibraryPath;
    final bindings = _Bindings(openCoreLibrary(path), path);
    final handle = bindings.create(width, height);
    if (handle == nullptr) {
      throw StateError('Le cœur Rust ne peut pas créer le document.');
    }
    final document = RustDocument._(bindings, handle, width, height);
    try {
      if (bindings.width(handle) != width ||
          bindings.height(handle) != height) {
        throw StateError('Dimensions du cœur incompatibles.');
      }
      document._refresh();
      return document;
    } catch (_) {
      document.dispose();
      rethrow;
    }
  }

  RustDocument._(this._bindings, this._handle, this.width, this.height);
  final _Bindings _bindings;
  Pointer<_EpDocument> _handle;
  final int width;
  final int height;
  List<StrokeData> _strokes = const [];
  Map<int, StrokeData> _snapshotByRevision = {};
  List<LayerData> _layers = const [];
  List<int> _paintOrder = const [];
  Set<int> _lockedLayers = const {};
  int? _pageZoneLayer;
  bool _hasPattern = false;
  List<int> _unlockedPaintOrder = const [];
  List<int> _madePaintOrder = const [];
  int _madeCount = 0;
  int _activeLayer = 0;
  int _paperRgb = whitePaper;
  int _redoCount = 0;
  int _undoCount = 0;
  int _exportJobs = 0;
  bool _backgroundInfoLoaded = false;
  BackgroundInfo? _backgroundInfo;

  static String get defaultLibraryPath {
    final configured = Platform.environment['EDUPAINT_CORE_LIBRARY'];
    if (configured != null && configured.isNotEmpty) return configured;
    final executable = File(Platform.resolvedExecutable).parent;
    if (Platform.isMacOS) {
      return '${executable.parent.path}/Frameworks/libedupaint_core.dylib';
    }
    if (Platform.isWindows) return '${executable.path}\\edupaint_core.dll';
    if (Platform.isLinux) return '${executable.path}/lib/libedupaint_core.so';
    // iPhone and iPad: the core is linked into the application itself.
    if (Platform.isIOS) return processCoreLibrary;
    // Android: the system finds the library of the application by its name.
    if (Platform.isAndroid) return 'libedupaint_core.so';
    throw UnsupportedError(
      'Color ne sait pas où trouver son cœur sur ce système.',
    );
  }

  void _checkAlive() {
    if (_handle == nullptr) throw StateError('Document déjà libéré.');
  }

  List<StrokeData> get strokes {
    _checkAlive();
    return _strokes;
  }

  int get count => strokes.length;

  /// Layers from the bottom of the stack to its top.
  List<LayerData> get layers {
    _checkAlive();
    return _layers;
  }

  /// Identifier of the layer that receives new objects.
  int get activeLayer {
    _checkAlive();
    return _activeLayer;
  }

  /// Indices of the objects of visible layers, in painting order: bottom
  /// layer first, and inside a layer in object order. Hidden layers are
  /// absent, so painting, hit testing and image exports share one sequence.
  List<int> get paintOrder {
    _checkAlive();
    return _paintOrder;
  }

  /// [paintOrder] without the objects of locked layers: what the child has
  /// drawn and can still change, never the page. The same list as
  /// [paintOrder] when no layer is locked.
  List<int> get unlockedPaintOrder {
    _checkAlive();
    return _unlockedPaintOrder;
  }

  /// Identifiers of the locked layers: those of a colouring page.
  Set<int> get lockedLayers {
    _checkAlive();
    return _lockedLayers;
  }

  /// Whether the layer [id] is locked: one of a colouring page.
  bool isLockedLayer(int id) => lockedLayers.contains(id);

  /// Whether the object at [index] lies on a locked layer: it belongs to a
  /// colouring page, and only the colour of its inside may change.
  bool isLockedObject(int index) {
    final locked = lockedLayers;
    return locked.isNotEmpty && locked.contains(strokes[index].layer);
  }

  /// The locked layer of the zones of a colouring page: the one under every
  /// layer of the child's; the lines of the page lie above them, and a page
  /// made of a drawing (Color 1.5) has nothing but lines. Null without one.
  int? get pageZoneLayer {
    _checkAlive();
    return _pageZoneLayer;
  }

  /// Whether this is a colouring page that draws its zones itself.
  bool get hasPageZones => pageZoneLayer != null;

  /// The layer of the pattern printed on a paper that helps, where there is
  /// one: the identifier the core gives it.
  static const paperPatternLayer = 3;

  /// Whether the object at [index] is the pattern of the paper, not drawn by
  /// anyone: the paint pot does not stop at it.
  bool isPaperPattern(int index) =>
      _hasPattern && strokes[index].layer == paperPatternLayer;

  /// Whether the object at [index] is a zone of a colouring page.
  bool isPageZone(int index) =>
      hasPageZones && strokes[index].layer == _pageZoneLayer;

  /// Whether the object at [index] is a zone of a colouring page that the
  /// paint pot coloured: its inside is no longer the white of the page.
  bool isColouredZone(int index) =>
      isPageZone(index) && strokes[index].colouredInside;

  /// [paintOrder] of what the child made: the objects of the layers that are
  /// not locked, and the zones of a colouring page that the paint pot
  /// coloured. What the film of the drawing has to show; the same list as
  /// [paintOrder] when no layer is locked.
  List<int> get madePaintOrder {
    _checkAlive();
    return _madePaintOrder;
  }

  /// How many objects the child made, on every layer, shown or hidden: all
  /// of them on a sheet without a page; on a colouring page, those of the
  /// layers that are not locked and the zones that the paint pot coloured,
  /// never the untouched zones nor the lines of the page. The number that
  /// the studio shows to the child.
  int get madeCount {
    _checkAlive();
    return _madeCount;
  }

  /// Colour of the sheet under the whole drawing; white for a new sheet.
  int get paperRgb {
    _checkAlive();
    return _paperRgb;
  }

  /// Objects of visible layers in painting order, for image exports.
  List<StrokeData> get visibleStrokes => [
    for (final index in paintOrder) _strokes[index],
  ];

  /// The catalogue text of the core: one stamp per line. See stamp_catalog.dart.
  static String readStampCatalog({String? libraryPath}) {
    final path = libraryPath ?? defaultLibraryPath;
    final bindings = _Bindings(openCoreLibrary(path), path);
    final text = bindings.stampCatalog();
    if (text == nullptr) {
      throw StateError('Le cœur ne peut pas fournir les tampons.');
    }
    try {
      final catalog = text.toDartString();
      // One line per stamp: the count the core announces is the count of
      // lines it wrote, or this library is not the one this program knows.
      final lines = catalog.split('\n').where((line) => line.isNotEmpty);
      if (lines.length != bindings.stampCount()) {
        throw StateError('Le catalogue de tampons du cœur est incohérent.');
      }
      return catalog;
    } finally {
      bindings.freeString(text); // Rust allocation: never free with calloc.
    }
  }

  // The functions below use no document: one set of bindings serves them
  // for the life of the process.
  static _Bindings? _processBindings;
  static _Bindings _process(String? libraryPath) {
    if (libraryPath != null) {
      return _Bindings(openCoreLibrary(libraryPath), libraryPath);
    }
    final path = defaultLibraryPath;
    final known = _processBindings;
    if (known != null && known.path == path) return known;
    return _processBindings = _Bindings(openCoreLibrary(path), path);
  }

  /// The pictures of the interface as the core describes them: one
  /// description after the other. See vector_art.dart.
  static String readArtCatalog({String? libraryPath}) {
    final bindings = _process(libraryPath);
    final text = bindings.artCatalog();
    if (text == nullptr) {
      throw StateError(
        'Le cœur ne peut pas fournir les dessins de l’interface.',
      );
    }
    try {
      final catalog = text.toDartString();
      // One « P » line per picture: the count the core announces is the
      // count of pictures it described.
      final pictures = catalog
          .split('\n')
          .where((line) => line.startsWith('P '))
          .length;
      if (pictures != bindings.artCount()) {
        throw StateError(
          'Les dessins de l’interface du cœur sont incohérents.',
        );
      }
      return catalog;
    } finally {
      bindings.freeString(text); // Rust allocation: never free with calloc.
    }
  }

  /// How many universes the core has (Color 1.2): 0 for a library older
  /// than this interface, which has none.
  static int universeCount({String? libraryPath}) {
    try {
      return _process(libraryPath).universeCount();
    } on ArgumentError {
      return 0;
    }
  }

  /// The first two lines of every universe, one after the other: what the
  /// catalogue reads of all of them when Color starts (Color 1.4). See
  /// [readUniverse]. Null when memory is short.
  static String? readUniverseHeads({String? libraryPath}) {
    final bindings = _process(libraryPath);
    final text = bindings.universeHeads();
    if (text == nullptr) return null;
    try {
      return text.toDartString();
    } finally {
      bindings.freeString(text);
    }
  }

  /// Universe [index] as the core describes it: a « U » line with its key,
  /// an « M » line with its description in JSON, then its pictures in the
  /// format of [readArtCatalog]. See universe.dart. Null when the core has
  /// no such universe.
  static String? readUniverse(int index, {String? libraryPath}) {
    if (index < 0) return null;
    final bindings = _process(libraryPath);
    final Pointer<Utf8> text;
    try {
      text = bindings.universe(index);
    } on ArgumentError {
      // A library older than this interface.
      return null;
    }
    if (text == nullptr) return null;
    try {
      return text.toDartString();
    } finally {
      bindings.freeString(text);
    }
  }

  /// The colouring pages of the core: for each one a « T » line, then its
  /// thumbnail in the format of [readArtCatalog]. See coloring_pages.dart.
  /// Throws when the library has no pages to give: one older than this
  /// interface, or one built without its pictures.
  static String readPageCatalog({String? libraryPath}) {
    final bindings = _process(libraryPath);
    final text = bindings.pageCatalog();
    if (text == nullptr) {
      throw StateError('Le cœur ne peut pas fournir les pages à colorier.');
    }
    try {
      // ASCII by contract; the accents of the titles travel as %XX.
      final catalog = text.toDartString();
      // One « T » line per page: the count the core announces is the count
      // of pages it described.
      final pages = catalog
          .split('\n')
          .where((line) => line.startsWith('T '))
          .length;
      if (pages != bindings.pageCount()) {
        throw StateError('Les pages à colorier du cœur sont incohérentes.');
      }
      return catalog;
    } finally {
      bindings.freeString(text); // Rust allocation: never free with calloc.
    }
  }

  /// The description of one SVG text, in the format of [readArtCatalog], or
  /// null when the core refuses it: not an SVG it reads, or one that uses
  /// what this version does not draw. Nothing the SVG refers to is opened.
  static String? describeSvg(String svg, {String? libraryPath}) {
    final bindings = _process(libraryPath);
    final bytes = utf8.encode(svg);
    final input = calloc<Uint8>(bytes.isEmpty ? 1 : bytes.length);
    try {
      input.asTypedList(bytes.length).setAll(0, bytes);
      final text = bindings.pictureFromSvg(input, bytes.length);
      if (text == nullptr) return null;
      try {
        return text.toDartString();
      } finally {
        bindings.freeString(text);
      }
    } finally {
      calloc.free(input);
    }
  }

  /// The notices of the libraries the core is built from, as the core
  /// carries them: entries separated by a line of eighty hyphens, each one
  /// the name of a library, an empty line, then its notice. Empty for a core
  /// that has no library, or none to name.
  static String thirdPartyNotices({String? libraryPath}) {
    final bindings = _process(libraryPath);
    final text = bindings.thirdPartyNotices();
    if (text == nullptr) return '';
    try {
      return text.toDartString();
    } finally {
      bindings.freeString(text); // Rust allocation: never free with calloc.
    }
  }

  /// The keys of the sounds of the core, in identifier order.
  static List<String> soundNames({String? libraryPath}) {
    final bindings = _process(libraryPath);
    final text = bindings.soundNames();
    if (text == nullptr) {
      throw StateError('Le cœur ne peut pas nommer ses sons.');
    }
    try {
      final names = <String>[];
      for (final line in text.toDartString().split('\n')) {
        if (line.isEmpty) continue;
        final fields = line.split('|');
        if (fields.length != 2 || int.tryParse(fields[0]) != names.length) {
          throw StateError('La liste des sons du cœur est incohérente.');
        }
        names.add(fields[1]);
      }
      if (names.length != bindings.soundCount()) {
        throw StateError('La liste des sons du cœur est incohérente.');
      }
      return names;
    } finally {
      bindings.freeString(text);
    }
  }

  /// The complete WAV file of one sound, owned by Dart; null for an
  /// identifier the core does not know.
  static Uint8List? soundWav(int id, {String? libraryPath}) {
    final bindings = _process(libraryPath);
    final size = bindings.soundWavSize(id);
    if (size == 0) return null;
    final buffer = calloc<Uint8>(size);
    try {
      if (bindings.copySoundWav(id, buffer, size) != size) return null;
      return Uint8List.fromList(buffer.asTypedList(size));
    } finally {
      calloc.free(buffer);
    }
  }

  /// Asks the core to play one sound through the system, without waiting.
  /// 0 handed to the system, 1 no player in the core on this system (the
  /// caller plays the WAV itself), -1 unknown identifier.
  static int playSound(int id, {String? libraryPath}) =>
      _process(libraryPath).soundPlay(id);

  /// An animated GIF to fill, picture by picture (« Emporter le film »).
  static GifFilm newFilm(int width, int height, {String? libraryPath}) {
    final bindings = _process(libraryPath);
    final film = bindings.filmNew(width, height);
    if (film == nullptr) throw ArgumentError('Taille de film hors limites.');
    return GifFilm._(bindings, film, width * height * 4);
  }

  /// Whether the voice of this system speaks [language] (0 French,
  /// 1 English): 0 yes, 1 the core has no voice here (the runner is asked),
  /// 2 no. It can take a second: never on the thread of the interface.
  static int voiceReady(int language, {String? libraryPath}) =>
      _process(libraryPath).voiceReady(language);

  /// Says [text] in place of what was being said: 0 handed to the voice, 1
  /// no voice in the core on this system, 2 it could not start, -1 refused.
  static int voiceSay(int language, String text, {String? libraryPath}) {
    final bytes = utf8.encode(text);
    final memory = malloc<Uint8>(bytes.length + 1);
    try {
      memory.asTypedList(bytes.length).setAll(0, bytes);
      return _process(libraryPath).voiceSay(language, memory, bytes.length);
    } finally {
      malloc.free(memory);
    }
  }

  static void voiceStop({String? libraryPath}) =>
      _process(libraryPath).voiceStop();

  /// Asks the core to open the print dialog of Windows for one image on one
  /// page: [rgba] holds [width] × [height] opaque pixels, rows from the top,
  /// and [jobName] is what the print queue shows. Returns at once: 0 started,
  /// 1 a request is still running, 2 refused as it is, 3 the core does not
  /// print on this system. [printResult] then says what became of it.
  static int printStart(
    Uint8List rgba,
    int width,
    int height,
    String jobName, {
    String? libraryPath,
  }) {
    final bindings = _process(libraryPath);
    final pixels = calloc<Uint8>(rgba.length);
    final name = jobName.toNativeUtf8();
    try {
      pixels.asTypedList(rgba.length).setAll(0, rgba);
      return bindings.printStart(pixels, width, height, name);
    } finally {
      calloc.free(name);
      calloc.free(pixels);
    }
  }

  /// What became of the request of [printStart]: its state (0 nothing asked,
  /// 1 running, 2 sent, 3 cancelled, 4 no printer, 5 refused) and, for a
  /// refusal, the error code of Windows. An end is said once.
  static (int, int) printResult({String? libraryPath}) {
    final code = calloc<Uint32>();
    try {
      final state = _process(libraryPath).printResult(code);
      return (state, code.value);
    } finally {
      calloc.free(code);
    }
  }

  /// Cached independently from vector snapshots because the background never
  /// changes for the lifetime of this document. No PNG bytes are copied here.
  BackgroundInfo? get backgroundInfo {
    _checkAlive();
    if (_backgroundInfoLoaded) return _backgroundInfo;
    final info = calloc<_EpBackgroundInfo>();
    try {
      final result = _bindings.backgroundInfo(_handle, info);
      if (result == 1) {
        final value = info.ref;
        if (value.width < 1 ||
            value.width > maxBackgroundDimension ||
            value.height < 1 ||
            value.height > maxBackgroundDimension ||
            value.width * value.height > maxBackgroundPixels ||
            value.width != width ||
            value.height != height ||
            value.byteCount < 57 ||
            value.byteCount > maxBackgroundBytes) {
          throw StateError('Le fond du projet viole le contrat C.');
        }
        _backgroundInfo = BackgroundInfo(
          width: value.width,
          height: value.height,
          byteCount: value.byteCount,
        );
      } else if (result != 0) {
        throw RustCoreException('la lecture des informations du fond', result);
      }
      _backgroundInfoLoaded = true;
      return _backgroundInfo;
    } finally {
      calloc.free(info);
    }
  }

  /// Returns detached bytes owned by Dart, or null for a vector-only document.
  /// Copy once for decoding; do not call this during painting or vector edits.
  Uint8List? copyBackgroundPng() {
    final info = backgroundInfo;
    if (info == null) return null;
    final buffer = calloc<Uint8>(info.byteCount);
    try {
      final copied = _bindings.copyBackgroundPng(
        _handle,
        buffer,
        info.byteCount,
      );
      if (copied != info.byteCount) {
        throw StateError('Le cœur n’a pas copié le fond complet.');
      }
      return Uint8List.fromList(buffer.asTypedList(copied));
    } finally {
      calloc.free(buffer);
    }
  }

  /// Cached native command counts, independent from visible object count.
  int get undoCount {
    _checkAlive();
    return _undoCount;
  }

  int get redoCount {
    _checkAlive();
    return _redoCount;
  }

  bool get canUndo {
    _checkAlive();
    return _undoCount > 0;
  }

  bool get canRedo {
    _checkAlive();
    return _redoCount > 0;
  }

  void addStroke(
    List<DocumentPoint> points, {
    required int rgb,
    required double width,
  }) {
    _checkAlive();
    if (points.isEmpty ||
        points.length > 100000 ||
        rgb < 0 ||
        rgb > 0xffffff ||
        !width.isFinite ||
        points.any((p) => !p.x.isFinite || !p.y.isFinite)) {
      throw ArgumentError('Trait non valide. Le document est inchangé.');
    }
    final buffer = calloc<_EpPoint>(points.length);
    try {
      for (var i = 0; i < points.length; i++) {
        buffer[i].x = points[i].x;
        buffer[i].y = points[i].y;
      }
      final result = _bindings.add(_handle, buffer, points.length, rgb, width);
      if (result != 0) throw RustCoreException('ce trait', result);
    } finally {
      calloc.free(buffer);
    }
    _refresh();
  }

  /// Adds an exact vector primitive. Rectangles and ellipses use opposite
  /// corners in either order. The Rust core also validates degenerate geometry.
  /// A contour has three points or more: no shape of two points makes one.
  void addShape(
    VectorKind kind,
    DocumentPoint start,
    DocumentPoint end, {
    required int rgb,
    required double width,
    int? fillRgb,
  }) {
    _checkAlive();
    if (kind == VectorKind.stroke ||
        kind == VectorKind.contour ||
        rgb < 0 ||
        rgb > 0xffffff ||
        !width.isFinite ||
        !start.x.isFinite ||
        !start.y.isFinite ||
        !end.x.isFinite ||
        !end.y.isFinite ||
        (fillRgb != null &&
            (fillRgb < 0 || fillRgb > 0xffffff || kind == VectorKind.line))) {
      throw ArgumentError('Forme non valide. Le document est inchangé.');
    }
    final style = calloc<_EpObjectStyle>();
    Pointer<_EpPoint> points = nullptr;
    try {
      points = calloc<_EpPoint>(2);
      points[0].x = start.x;
      points[0].y = start.y;
      points[1].x = end.x;
      points[1].y = end.y;
      style.ref.kind = kind.index;
      style.ref.fillEnabled = fillRgb == null ? 0 : 1;
      style.ref.fillRgb = fillRgb ?? 0;
      final result = _bindings.addShape(_handle, points, style, rgb, width);
      if (result != 0) {
        throw RustCoreException('cette forme', result);
      }
    } finally {
      calloc.free(points);
      calloc.free(style);
    }
    _refresh();
  }

  /// Fills two native corner points; the caller frees the returned buffer.
  Pointer<_EpPoint> _corners(DocumentPoint first, DocumentPoint second) {
    final points = calloc<_EpPoint>(2);
    points[0].x = first.x;
    points[0].y = first.y;
    points[1].x = second.x;
    points[1].y = second.y;
    return points;
  }

  static bool _validBox(DocumentPoint first, DocumentPoint second) =>
      first.x.isFinite &&
      first.y.isFinite &&
      second.x.isFinite &&
      second.y.isFinite;

  /// Adds a text whose laid-out box has the two given opposite corners.
  /// [text] must already be normalized: see normalizeTextInput.
  void addText(
    DocumentPoint first,
    DocumentPoint second, {
    required String text,
    required int rgb,
    required double size,
    int font = 0,
  }) {
    _checkAlive();
    final encoded = utf8.encode(text);
    if (!_validBox(first, second) ||
        rgb < 0 ||
        rgb > 0xffffff ||
        font < 0 ||
        font >= textFontCount ||
        !size.isFinite ||
        encoded.isEmpty ||
        encoded.length > maxTextBytes) {
      throw ArgumentError('Texte non valide. Le document est inchangé.');
    }
    Pointer<_EpPoint> points = nullptr;
    Pointer<Uint8> bytes = nullptr;
    try {
      points = _corners(first, second);
      bytes = calloc<Uint8>(encoded.length);
      bytes.asTypedList(encoded.length).setAll(0, encoded);
      final result = _bindings.addText(
        _handle,
        points,
        rgb,
        size,
        font,
        bytes,
        encoded.length,
      );
      if (result != 0) throw RustCoreException('ce texte', result);
    } finally {
      calloc.free(bytes);
      calloc.free(points);
    }
    _refresh();
  }

  /// Replaces characters, box, colour and size of a text in one undo step.
  /// Returns false when nothing changed.
  bool setText(
    int index,
    DocumentPoint first,
    DocumentPoint second, {
    required String text,
    required int rgb,
    required double size,
    int? font,
  }) {
    _checkIndex(index);
    final encoded = utf8.encode(text);
    final kept = font ?? _strokes[index].font;
    if (!_validBox(first, second) ||
        rgb < 0 ||
        rgb > 0xffffff ||
        kept < 0 ||
        kept >= textFontCount ||
        !size.isFinite ||
        encoded.isEmpty ||
        encoded.length > maxTextBytes) {
      throw ArgumentError('Texte non valide. Le document est inchangé.');
    }
    Pointer<_EpPoint> points = nullptr;
    Pointer<Uint8> bytes = nullptr;
    try {
      points = _corners(first, second);
      bytes = calloc<Uint8>(encoded.length);
      bytes.asTypedList(encoded.length).setAll(0, encoded);
      return _finishObjectChange(
        _bindings.setText(
          _handle,
          index,
          points,
          rgb,
          size,
          kept,
          bytes,
          encoded.length,
        ),
        'la modification du texte',
      );
    } finally {
      calloc.free(bytes);
      calloc.free(points);
    }
  }

  /// Adds the catalogue stamp [stamp], scaled into the box of two corners.
  void addStamp(
    DocumentPoint first,
    DocumentPoint second, {
    required int stamp,
    required int rgb,
  }) {
    if (ownStampDrawing(stamp) != null) {
      return addObject(
        VectorKind.stamp,
        [first, second],
        rgb: rgb,
        width: 1,
        param: stamp,
      );
    }
    _checkAlive();
    if (!_validBox(first, second) ||
        stamp < 0 ||
        stamp > 0xffffffff ||
        rgb < 0 ||
        rgb > 0xffffff) {
      throw ArgumentError('Tampon non valide. Le document est inchangé.');
    }
    Pointer<_EpPoint> points = nullptr;
    try {
      points = _corners(first, second);
      final result = _bindings.addStamp(_handle, points, stamp, rgb);
      if (result != 0) throw RustCoreException('ce tampon', result);
    } finally {
      calloc.free(points);
    }
    _refresh();
  }

  /// Adds any object with what Color 1.1 gives it, in one undoable command:
  /// its [look], the [pressures] of a stylus (freehand, one a point), the
  /// [rings] of a contour with holes, its points rounded to 1/2^[quant] of a
  /// unit (or exact), on top of the active layer or, [bottom], under what it
  /// holds (the zone of the paint pot). [param] is a text's font or a
  /// stamp's drawing; [text] the characters of a text.
  void addObject(
    VectorKind kind,
    List<DocumentPoint> points, {
    required int rgb,
    required double width,
    int? fillRgb,
    ObjectLook look = ObjectLook.plain,
    Uint8List? pressures,
    List<int>? rings,
    int param = 0,
    String? text,
    int quant = exactPoints,
    bool bottom = false,
    int? above,
  }) => addObjects([
    NewObject(
      kind,
      points,
      rgb: rgb,
      width: width,
      fillRgb: fillRgb,
      look: look,
      pressures: pressures,
      rings: rings,
      param: param,
      text: text,
      quant: quant,
      bottom: bottom,
      above: above,
    ),
  ]);

  /// Adds [objects] (1 to 16) in order, as one command: one undo takes them
  /// all away (a stroke and its mirror). Nothing changes unless all can join.
  void addObjects(List<NewObject> objects) {
    _checkAlive();
    if (objects.isEmpty ||
        objects.length > 16 ||
        objects.any((o) => !o.valid)) {
      throw ArgumentError('Objet non valide. Le document est inchangé.');
    }
    using((arena) {
      final native = arena<_EpNewObject>(objects.length);
      for (var i = 0; i < objects.length; i++) {
        objects[i]._write(native[i], arena);
      }
      final result = objects.length == 1
          ? _bindings.addObject(_handle, native)
          : _bindings.addObjects(_handle, native, objects.length);
      if (result != 0) throw RustCoreException('cet objet', result);
    });
    _refresh();
  }

  /// Replaces the fill and the look of object [index] in one undoable
  /// command; its outline colour and width stay. On a locked layer only the
  /// colour and gradient of a fill it already has may change. False when
  /// nothing changed.
  bool setObjectPaint(int index, {int? fillRgb, required ObjectLook look}) {
    _checkIndex(index);
    if (fillRgb != null && (fillRgb < 0 || fillRgb > 0xffffff)) {
      throw ArgumentError('Remplissage invalide.');
    }
    final style = calloc<_EpObjectStyle>();
    final native = calloc<_EpObjectLook>();
    try {
      style.ref.kind = _strokes[index].kind.index;
      style.ref.fillEnabled = fillRgb == null ? 0 : 1;
      style.ref.fillRgb = fillRgb ?? 0;
      _writeLook(native.ref, look);
      return _finishObjectChange(
        _bindings.setObjectPaint(_handle, index, style, native),
        'le changement de peinture',
      );
    } finally {
      calloc.free(native);
      calloc.free(style);
    }
  }

  /// One rub of the eraser along [path] (centres, [radius] in sheet units):
  /// the lines of the objects of [cut] it reaches are cut, the objects of
  /// [removed] go whole. [merge] joins the last rub when nothing was undone
  /// since: true for every call of a gesture after its first. Returns the
  /// number of objects changed.
  int erase(
    List<DocumentPoint> path,
    double radius, {
    List<int> cut = const [],
    List<int> removed = const [],
    bool merge = false,
  }) {
    _checkAlive();
    if (path.isEmpty ||
        path.length > 100000 ||
        !radius.isFinite ||
        radius <= 0 ||
        path.any((p) => !p.x.isFinite || !p.y.isFinite)) {
      throw ArgumentError('Gomme non valide.');
    }
    final points = calloc<_EpPoint>(path.length);
    Pointer<Size> cutBuffer = nullptr;
    Pointer<Size> removedBuffer = nullptr;
    try {
      for (var i = 0; i < path.length; i++) {
        points[i].x = path[i].x;
        points[i].y = path[i].y;
      }
      if (cut.isNotEmpty) {
        cutBuffer = calloc<Size>(cut.length);
        for (var i = 0; i < cut.length; i++) {
          cutBuffer[i] = cut[i];
        }
      }
      if (removed.isNotEmpty) {
        removedBuffer = calloc<Size>(removed.length);
        for (var i = 0; i < removed.length; i++) {
          removedBuffer[i] = removed[i];
        }
      }
      final result = _bindings.erase(
        _handle,
        points,
        path.length,
        radius,
        cutBuffer,
        cut.length,
        removedBuffer,
        removed.length,
        merge ? 1 : 0,
      );
      if (result < 0) throw RustCoreException('la gomme', result);
      if (result > 0) _refresh();
      return result;
    } finally {
      calloc.free(removedBuffer);
      calloc.free(cutBuffer);
      calloc.free(points);
    }
  }

  /// One call of a rub of the eraser of Color 1.3 along [path] (centres,
  /// [radius] in sheet units): each element of [targets] that it reaches
  /// keeps a hole there. [targets] are those whose boxes it may reach, on
  /// unlocked and visible layers; the core decides. [merge] joins the rub
  /// of this gesture: true for every call after its first. Returns the
  /// number of elements changed.
  int rub(
    List<DocumentPoint> path,
    double radius, {
    required List<int> targets,
    bool merge = false,
  }) {
    _checkAlive();
    if (path.isEmpty ||
        path.length > 100000 ||
        !radius.isFinite ||
        radius <= 0 ||
        radius > 4096 ||
        path.any((p) => !p.x.isFinite || !p.y.isFinite)) {
      throw ArgumentError('Gomme non valide.');
    }
    if (targets.isEmpty) return 0;
    final points = calloc<_EpPoint>(path.length);
    final indices = calloc<Size>(targets.length);
    try {
      for (var i = 0; i < path.length; i++) {
        points[i].x = path[i].x;
        points[i].y = path[i].y;
      }
      for (var i = 0; i < targets.length; i++) {
        indices[i] = targets[i];
      }
      final result = _bindings.rub(
        _handle,
        points,
        path.length,
        radius,
        indices,
        targets.length,
        merge ? 1 : 0,
      );
      if (result < 0) throw RustCoreException('la gomme', result);
      if (result > 0) _refresh();
      return result;
    } finally {
      calloc.free(indices);
      calloc.free(points);
    }
  }

  /// Ends the rub of the eraser: the elements it erased all over leave the
  /// drawing, in its step for Annuler. Returns how many left.
  int endRub() {
    _checkAlive();
    final result = _bindings.rubEnd(_handle);
    if (result < 0) throw RustCoreException('la gomme', result);
    if (result > 0) _refresh();
    return result;
  }

  /// What the stroke [points], drawn with the magnet tool, becomes by
  /// geometric fitting, kept on this sheet; null when it looks like nothing
  /// simple and stays as drawn.
  RecognisedShape? recogniseShape(List<DocumentPoint> points) {
    _checkAlive();
    if (points.isEmpty || points.length > 100000) return null;
    final input = calloc<_EpPoint>(points.length);
    final kind = calloc<Uint32>();
    final output = calloc<_EpPoint>(maxShapeCorners);
    final count = calloc<Size>();
    final rotation = calloc<Float>();
    try {
      for (var i = 0; i < points.length; i++) {
        input[i].x = points[i].x;
        input[i].y = points[i].y;
      }
      final result = _bindings.recogniseShape(
        _handle,
        input,
        points.length,
        kind,
        output,
        maxShapeCorners,
        count,
        rotation,
      );
      if (result < 0) throw RustCoreException('la forme aimantée', result);
      if (result == 0) return null;
      if (kind.value != 0 &&
              kind.value != VectorKind.line.index &&
              kind.value != VectorKind.rectangle.index &&
              kind.value != VectorKind.ellipse.index &&
              kind.value != VectorKind.contour.index ||
          count.value < 2 ||
          count.value > maxShapeCorners) {
        throw StateError('Forme aimantée incompatible avec le contrat C.');
      }
      return RecognisedShape(
        VectorKind.values[kind.value],
        List.unmodifiable([
          for (var i = 0; i < count.value; i++)
            DocumentPoint(output[i].x, output[i].y),
        ]),
        rotation.value,
      );
    } finally {
      calloc.free(rotation);
      calloc.free(count);
      calloc.free(output);
      calloc.free(kind);
      calloc.free(input);
    }
  }

  /// a and b mixed as paint mixes: [amount] 0 is a, 1 is b; blue and yellow
  /// give green (Kubelka–Munk of one constant, in the core).
  static int mixColours(int a, int b, double amount, {String? libraryPath}) {
    if (a < 0 || a > 0xffffff || b < 0 || b > 0xffffff || !amount.isFinite) {
      throw ArgumentError('Couleurs à mélanger invalides.');
    }
    return _process(libraryPath).mixColours(a, b, amount.clamp(0.0, 1.0));
  }

  /// [count] colours (2 to 64) evenly along a gradient from a to b, through
  /// Oklab: a first, b last.
  static List<int> gradientColours(
    int a,
    int b,
    int count, {
    String? libraryPath,
  }) {
    final out = calloc<Uint32>(count < 1 ? 1 : count);
    try {
      final result = _process(libraryPath).gradientColours(a, b, count, out);
      if (result != 0) throw RustCoreException('le dégradé', result);
      return List.unmodifiable(out.asTypedList(count));
    } finally {
      calloc.free(out);
    }
  }

  /// The marks a stroke being drawn shows from its segment [from] on: those
  /// the object will keep, the first ones unchanged as it grows. Null for a
  /// tool painted as a line.
  static ObjectMarks? strokeMarks(
    List<DocumentPoint> points, {
    Uint8List? pressures,
    required double width,
    required int rgb,
    required BrushTool tool,
    int seed = 0,
    int from = 0,
    String? libraryPath,
  }) {
    if (points.isEmpty ||
        points.length > 100000 ||
        (pressures != null && pressures.length != points.length)) {
      return null;
    }
    if (!tool.paintsMarks && pressures == null) return null;
    final bindings = _process(libraryPath);
    final input = calloc<_EpPoint>(points.length);
    Pointer<Uint8> pressed = nullptr;
    final needed = calloc<Size>(2);
    try {
      for (var i = 0; i < points.length; i++) {
        input[i].x = points[i].x;
        input[i].y = points[i].y;
      }
      if (pressures != null) {
        pressed = calloc<Uint8>(pressures.length);
        pressed.asTypedList(pressures.length).setAll(0, pressures);
      }
      int call(
        Pointer<_EpMark> marks,
        int markRoom,
        Pointer<_EpPoint> out,
        int pointRoom,
      ) => bindings.strokeMarks(
        input,
        points.length,
        pressed,
        width,
        rgb,
        tool.code,
        seed,
        from,
        marks,
        markRoom,
        out,
        pointRoom,
        needed,
        needed + 1,
      );
      final first = call(nullptr, 0, nullptr, 0);
      if (first == -2) throw const RustCoreException('les marques', -2);
      final (markCount, pointCount) = (needed[0], needed[1]);
      if (markCount == 0) return ObjectMarks.empty;
      return _copyMarks(
        markCount,
        pointCount,
        (marks, out) => call(marks, markCount, out, pointCount),
      );
    } finally {
      calloc.free(needed);
      calloc.free(pressed);
      calloc.free(input);
    }
  }

  /// A trait being drawn, kept by the core while it grows (Color 1.4):
  /// see [RustLiveStroke]. Null for a tool painted as a line without
  /// pressures, or when the core cannot make it.
  static RustLiveStroke? liveStroke({
    required double width,
    required int rgb,
    required BrushTool tool,
    int seed = 0,
    bool pressed = false,
    String? libraryPath,
  }) {
    if (!tool.paintsMarks && !pressed) return null;
    final bindings = _process(libraryPath);
    final handle = bindings.liveStrokeNew(
      width,
      rgb,
      tool.code,
      seed,
      pressed ? 1 : 0,
    );
    if (handle == nullptr) return null;
    return RustLiveStroke._(bindings, handle, pressed);
  }

  /// The outline of one of the shapes of 1.1 in the box of corners [a] and
  /// [b], as the points of a contour.
  static List<DocumentPoint> shapeOutline(
    NewShape shape,
    DocumentPoint a,
    DocumentPoint b, {
    String? libraryPath,
  }) {
    final bindings = _process(libraryPath);
    final first = calloc<_EpPoint>();
    final second = calloc<_EpPoint>();
    final count = calloc<Size>();
    Pointer<_EpPoint> out = nullptr;
    try {
      first.ref
        ..x = a.x
        ..y = a.y;
      second.ref
        ..x = b.x
        ..y = b.y;
      bindings.shapeOutline(
        shape.index,
        first.ref,
        second.ref,
        nullptr,
        0,
        count,
      );
      if (count.value < 3 || count.value > 1440) {
        throw ArgumentError('Forme sans largeur ni hauteur.');
      }
      out = calloc<_EpPoint>(count.value);
      final result = bindings.shapeOutline(
        shape.index,
        first.ref,
        second.ref,
        out,
        count.value,
        count,
      );
      if (result != 0) throw RustCoreException('cette forme', result);
      return List.unmodifiable([
        for (var i = 0; i < count.value; i++) DocumentPoint(out[i].x, out[i].y),
      ]);
    } finally {
      calloc.free(out);
      calloc.free(count);
      calloc.free(second);
      calloc.free(first);
    }
  }

  /// The zone the paint pot fills from pixel ([x], [y]) of [mask], a [width]
  /// × [height] image of the drawing's ink (128 or more is ink): gaps
  /// narrower than twice [radius] pixels plugged (0: the plain flood fill).
  /// [fillZone] in an isolate of its own (Color 1.4): the interface goes on
  /// drawing its frames while the core looks for the zone, which for a zone
  /// as large as the sheet takes a tenth of a second or more on a slow
  /// machine. The mask is copied to the isolate; nothing else is shared.
  static Future<FillZone> fillZoneApart(
    Uint8List mask,
    int width,
    int height,
    int x,
    int y,
    int radius, {
    String? libraryPath,
  }) {
    final library = libraryPath ?? defaultLibraryPath;
    return Isolate.run(
      () => fillZone(mask, width, height, x, y, radius, libraryPath: library),
    );
  }

  static FillZone fillZone(
    Uint8List mask,
    int width,
    int height,
    int x,
    int y,
    int radius, {
    String? libraryPath,
  }) {
    if (width < 1 ||
        height < 1 ||
        width > 4096 ||
        height > 4096 ||
        mask.length != width * height) {
      throw ArgumentError('Masque invalide.');
    }
    final bindings = _process(libraryPath);
    // Room for the most a zone may hold, so that the core finds it once.
    const pointRoom = 100000, ringRoom = 4096;
    final native = calloc<Uint8>(mask.length);
    final counts = calloc<Size>(2);
    final points = calloc<_EpPoint>(pointRoom);
    final rings = calloc<Uint32>(ringRoom);
    try {
      native.asTypedList(mask.length).setAll(0, mask);
      final result = bindings.fillZone(
        native,
        width,
        height,
        x,
        y,
        radius,
        points,
        pointRoom,
        rings,
        ringRoom,
        counts,
        counts + 1,
      );
      if (result == 0) return const FillZone.onInk();
      if (result == 2) return const FillZone.wholeSheet();
      final (pointCount, ringCount) = (counts[0], counts[1]);
      if (result != 1 ||
          pointCount < 3 ||
          pointCount > pointRoom ||
          ringCount < 1 ||
          ringCount > ringRoom) {
        throw RustCoreException('le pot de peinture', result);
      }
      return FillZone.rings(
        DocumentPoints.adopt(
          Float32List.fromList(
            points.cast<Float>().asTypedList(pointCount * 2),
          ),
        ),
        Uint32List.fromList(rings.asTypedList(ringCount)),
      );
    } finally {
      calloc.free(rings);
      calloc.free(points);
      calloc.free(counts);
      calloc.free(native);
    }
  }

  void _checkLayerPosition(int position) {
    _checkAlive();
    if (position < 0 || position >= _layers.length) {
      throw RangeError.index(position, _layers);
    }
  }

  /// Chooses where new objects go. Not an edit: nothing to undo or save.
  /// A locked layer never receives them: the core refuses it.
  void setActiveLayer(int id) {
    _checkAlive();
    if (_lockedLayers.contains(id)) {
      throw ArgumentError(
        'Ce calque est verrouillé : on ne dessine pas dessus.',
      );
    }
    // An identifier is one of 0..15; a larger number must not reach the
    // 32-bit parameter, which would silently keep its low bits.
    if (id < 0 ||
        id >= maxLayers ||
        _bindings.setActiveLayer(_handle, id) != 0) {
      throw ArgumentError('Calque inconnu.');
    }
    _activeLayer = id;
  }

  /// Adds an empty layer above the active one and makes it active.
  void addLayer() {
    _checkAlive();
    final result = _bindings.addLayer(_handle);
    if (result != 1) throw RustCoreException('l’ajout du calque', result);
    _refresh();
  }

  /// Removes a layer and its objects; undo restores both.
  void removeLayer(int position) {
    _checkLayerPosition(position);
    final result = _bindings.removeLayer(_handle, position);
    if (result != 1) {
      throw RustCoreException('la suppression du calque', result);
    }
    _refresh();
  }

  bool reorderLayer(int from, int to) {
    _checkLayerPosition(from);
    _checkLayerPosition(to);
    return _finishObjectChange(
      _bindings.reorderLayer(_handle, from, to),
      'le déplacement du calque',
    );
  }

  bool setLayerVisible(int position, bool visible) {
    _checkLayerPosition(position);
    return _finishObjectChange(
      _bindings.setLayerVisible(_handle, position, visible ? 1 : 0),
      'l’affichage du calque',
    );
  }

  /// Moves an object in front of the objects of another layer. Its index
  /// becomes the last one.
  bool setObjectLayer(int index, int layerId) {
    _checkIndex(index);
    if (layerId < 0 || layerId >= maxLayers) {
      throw ArgumentError('Calque inconnu.');
    }
    return _finishObjectChange(
      _bindings.setObjectLayer(_handle, index, layerId),
      'le changement de calque',
    );
  }

  /// Colours the sheet in one undo step. Returns false for the same colour.
  bool setPaperColor(int rgb) {
    _checkAlive();
    if (rgb < 0 || rgb > 0xffffff) throw ArgumentError('Couleur invalide.');
    return _finishObjectChange(
      _bindings.setPaperColor(_handle, rgb),
      'la couleur de la feuille',
    );
  }

  /// Resizes an object around its centre in one undo step; the core keeps it
  /// whole on the sheet. [width] is its new outline width (a stamp keeps 1).
  /// Texts are resized with setText, from a freshly measured box. Returns
  /// false when nothing changes; throws when the object would not fit.
  bool scaleObject(int index, double factor, {required double width}) {
    _checkIndex(index);
    if (!factor.isFinite || factor <= 0 || !width.isFinite) {
      throw ArgumentError('Taille invalide.');
    }
    return _finishObjectChange(
      _bindings.scaleObject(_handle, index, factor, width),
      'le changement de taille',
    );
  }

  void _checkIndex(int index) {
    _checkAlive();
    if (index < 0 || index >= count) throw RangeError.index(index, _strokes);
  }

  bool _finishObjectChange(int result, String operation) {
    if (result < 0) throw RustCoreException(operation, result);
    if (result > 1) throw StateError('Réponse de modification inattendue.');
    if (result == 1) _refresh();
    return result == 1;
  }

  /// A UI gesture can request native clamping at commit time. The core owns
  /// higher-precision transforms, so rounded Dart snapshots cannot determine
  /// the exact available distance at a page edge.
  bool moveObject(int index, double dx, double dy, {bool constrain = false}) {
    _checkIndex(index);
    if (!dx.isFinite || !dy.isFinite) {
      throw ArgumentError('Déplacement invalide.');
    }
    if (constrain) {
      final delta = _constrainMovement(index, dx, dy);
      dx = delta.dx;
      dy = delta.dy;
    }
    return _finishObjectChange(
      _bindings.moveObject(_handle, index, dx, dy),
      'le déplacement',
    );
  }

  /// Repositions an object at its final index: zero is backmost, count - 1
  /// frontmost. Content revisions are preserved, so cached StrokeData and their
  /// point lists are reused; only the ordered snapshot list changes.
  bool reorderObject(int from, int to) {
    _checkIndex(from);
    _checkIndex(to);
    return _finishObjectChange(
      _bindings.reorderObject(_handle, from, to),
      'le changement d’ordre',
    );
  }

  bool removeObject(int index) {
    _checkIndex(index);
    return _finishObjectChange(
      _bindings.removeObject(_handle, index),
      'la suppression',
    );
  }

  bool duplicateObject(
    int index,
    double dx,
    double dy, {
    bool constrain = false,
  }) {
    _checkIndex(index);
    if (!dx.isFinite || !dy.isFinite) {
      throw ArgumentError('Déplacement invalide.');
    }
    if (constrain) {
      final delta = _constrainMovement(index, dx, dy);
      dx = delta.dx;
      dy = delta.dy;
    }
    return _finishObjectChange(
      _bindings.duplicateObject(_handle, index, dx, dy),
      'la copie',
    );
  }

  ({double dx, double dy}) _constrainMovement(int index, double dx, double dy) {
    final output = calloc<_EpPoint>();
    try {
      final result = _bindings.constrainObjectMovement(
        _handle,
        index,
        dx,
        dy,
        output,
      );
      if (result != 0) {
        throw RustCoreException('le déplacement dans la feuille', result);
      }
      return (dx: output.ref.x, dy: output.ref.y);
    } finally {
      calloc.free(output);
    }
  }

  bool setObjectStyle(
    int index, {
    required int rgb,
    required double width,
    int? fillRgb,
  }) {
    _checkIndex(index);
    if (rgb < 0 ||
        rgb > 0xffffff ||
        !width.isFinite ||
        (fillRgb != null && (fillRgb < 0 || fillRgb > 0xffffff))) {
      throw ArgumentError('Style invalide.');
    }
    return _finishObjectChange(
      _bindings.setObjectStyle(
        _handle,
        index,
        rgb,
        width,
        fillRgb == null ? 0 : 1,
        fillRgb ?? 0,
      ),
      'le changement de style',
    );
  }

  bool undo() => _changeHistory(_bindings.undo, 'l’annulation');
  bool redo() => _changeHistory(_bindings.redo, 'le rétablissement');

  bool _changeHistory(
    int Function(Pointer<_EpDocument>) operation,
    String name,
  ) {
    _checkAlive();
    final result = operation(_handle);
    if (result < 0) throw RustCoreException(name, result);
    if (result > 1) {
      throw StateError('Réponse d’historique inattendue : $result.');
    }
    if (result == 1) _refresh();
    return result == 1;
  }

  // Refresh only changed objects after a mutation, never during a frame paint.
  void _refresh() {
    _checkAlive();
    _installCache(_readDocumentCache(_bindings, _handle, _snapshotByRevision));
  }

  void _installCache(_DocumentCache cache) {
    _strokes = cache.strokes;
    _snapshotByRevision = cache.byRevision;
    _layers = cache.layers;
    _paintOrder = cache.paintOrder;
    final locked = {
      for (final layer in cache.layers)
        if (layer.locked) layer.id,
    };
    _lockedLayers = Set.unmodifiable(locked);
    final under = cache.layers.isNotEmpty && cache.layers.first.locked
        ? cache.layers.first.id
        : null;
    final zones = under == paperPatternLayer ? null : under;
    _pageZoneLayer = zones;
    _hasPattern = under == paperPatternLayer;
    if (locked.isEmpty) {
      _unlockedPaintOrder = cache.paintOrder;
      _madePaintOrder = cache.paintOrder;
      _madeCount = cache.strokes.length;
    } else {
      final strokes = cache.strokes;
      _unlockedPaintOrder = List.unmodifiable([
        for (final index in cache.paintOrder)
          if (!locked.contains(strokes[index].layer)) index,
      ]);
      bool made(StrokeData object) =>
          !locked.contains(object.layer) ||
          (object.layer == zones && object.colouredInside);
      _madePaintOrder = List.unmodifiable([
        for (final index in cache.paintOrder)
          if (made(strokes[index])) index,
      ]);
      _madeCount = strokes.where(made).length;
    }
    _activeLayer = cache.activeLayer;
    _paperRgb = cache.paperRgb;
    _undoCount = cache.undo;
    _redoCount = cache.redo;
  }

  /// Captures the visible document before the first await. The worker never
  /// receives this mutable document: it borrows a separately owned snapshot.
  /// The caller may edit or dispose this document while the export proceeds.
  Future<Uint8List> exportProjectAsync() => _exportSnapshot(svg: false);

  /// Produces UTF-8 bytes off the caller's isolate, without a large intermediate
  /// Dart String or UTF-8 conversion on the interactive path.
  Future<Uint8List> exportSvgBytesAsync() => _exportSnapshot(svg: true);

  Future<Uint8List> _exportSnapshot({required bool svg}) async {
    _checkAlive();
    if (_exportJobs >= 2) {
      throw StateError('Deux préparations de ce dessin sont déjà en cours.');
    }
    _exportJobs++;
    Pointer<Int32> status = nullptr;
    Pointer<_EpExportSnapshot> snapshot = nullptr;
    try {
      status = calloc<Int32>();
      snapshot = _bindings.snapshotNew(_handle, status);
      if (snapshot == nullptr) {
        throw RustCoreException('la préparation de l’export', status.value);
      }
      final transferred = await _runExportWorker((
        path: _bindings.path,
        address: snapshot.address,
        svg: svg,
      ));
      return transferred.materialize().asUint8List();
    } finally {
      // Covers spawn failure, serialization error and successful transfer. The
      // synchronous worker has stopped borrowing before its future completes.
      if (snapshot != nullptr) _bindings.snapshotFree(snapshot);
      calloc.free(status);
      _exportJobs--;
    }
  }

  /// Captures now, then serializes/writes/flushes a new private temporary file
  /// entirely in a worker. Returns only its byte length, never encoded bytes.
  /// The caller owns a prepared file only after this future succeeds. On error,
  /// the worker cleans only a file whose exclusive creation it completed.
  /// The existing project format and two-export snapshot bound are unchanged.
  Future<int> prepareProjectFile(String temporaryPath) async {
    _checkAlive();
    if (_exportJobs >= 2) {
      throw StateError('Deux préparations de ce dessin sont déjà en cours.');
    }
    _exportJobs++;
    Pointer<Int32> status = nullptr;
    Pointer<_EpExportSnapshot> snapshot = nullptr;
    try {
      status = calloc<Int32>();
      snapshot = _bindings.snapshotNew(_handle, status);
      if (snapshot == nullptr) {
        throw RustCoreException(
          'la préparation de la récupération',
          status.value,
        );
      }
      return await _runProjectFileWorker((
        libraryPath: _bindings.path,
        address: snapshot.address,
        temporaryPath: temporaryPath,
      ));
    } finally {
      // Isolate.run completes after its asynchronous worker has stopped borrowing.
      if (snapshot != nullptr) _bindings.snapshotFree(snapshot);
      calloc.free(status);
      _exportJobs--;
    }
  }

  String exportSvg() {
    _checkAlive();
    final text = _bindings.export(_handle);
    if (text == nullptr) {
      throw StateError('Le cœur ne peut pas préparer le SVG.');
    }
    try {
      return text.toDartString();
    } finally {
      _bindings.freeString(text); // Rust allocation: never free with calloc.
    }
  }

  /// The room a project of this drawing needs, a little more than its bytes
  /// (version 6, ep_project_bound), without writing it.
  int get projectByteLength {
    _checkAlive();
    final size = _bindings.projectBound(_handle);
    if (size < 36 || size > 2 * maxProjectBytes) {
      throw StateError('Taille du projet incompatible avec le contrat C.');
    }
    return size;
  }

  /// Returns an independent binary project of version 6, its blocks
  /// compressed where that makes them smaller: vectors, dimensions, layers,
  /// everything Color 1.1 adds, and any PNG. Undo remains available after
  /// reopening; redo history is not persisted.
  Uint8List exportProject() {
    final bound = projectByteLength;
    final buffer = calloc<Uint8>(bound);
    final length = calloc<Size>();
    try {
      final result = _bindings.writeProject(_handle, buffer, bound, 1, length);
      if (result != 0) {
        throw RustCoreException('l’enregistrement du projet', result);
      }
      if (length.value < 36 || length.value > bound) {
        throw StateError('Taille du projet incompatible avec le contrat C.');
      }
      return Uint8List.fromList(buffer.asTypedList(length.value));
    } finally {
      calloc.free(length);
      calloc.free(buffer);
    }
  }

  /// The project as Color 1.0 wrote it: the oldest of versions 2 to 5 that
  /// keeps the drawing (ep_copy_project), or null when only version 6 keeps
  /// it. What Color 1.1 saves is [exportProject]; this one serves the checks
  /// of the core.
  Uint8List? exportLegacyProject() {
    _checkAlive();
    final size = _bindings.projectSize(_handle);
    if (size == 0) return null;
    if (size < 36 || size > maxProjectBytes) {
      throw StateError('Taille du projet incompatible avec le contrat C.');
    }
    final buffer = calloc<Uint8>(size);
    try {
      final result = _bindings.copyProject(_handle, buffer, size);
      if (result != 0) {
        throw RustCoreException('l’enregistrement du projet', result);
      }
      return Uint8List.fromList(buffer.asTypedList(size));
    } finally {
      calloc.free(buffer);
    }
  }

  void dispose() {
    if (_handle == nullptr) return;
    _bindings.free(_handle);
    _handle = nullptr;
    _strokes = const [];
    _snapshotByRevision = {};
    _layers = const [];
    _paintOrder = const [];
    _lockedLayers = const {};
    _pageZoneLayer = null;
    _unlockedPaintOrder = const [];
    _madePaintOrder = const [];
    _madeCount = 0;
    _activeLayer = 0;
    _redoCount = 0;
    _undoCount = 0;
    _backgroundInfo = null;
    _backgroundInfoLoaded = false;
  }
}

final class _DocumentCache {
  const _DocumentCache(
    this.strokes,
    this.byRevision,
    this.undo,
    this.redo,
    this.layers,
    this.paintOrder,
    this.activeLayer,
    this.paperRgb,
  );
  final List<StrokeData> strokes;
  final Map<int, StrokeData> byRevision;
  final int undo;
  final int redo;
  final List<LayerData> layers;
  final List<int> paintOrder;
  final int activeLayer;
  final int paperRgb;
}

_DocumentCache _readDocumentCache(
  _Bindings bindings,
  Pointer<_EpDocument> handle,
  Map<int, StrokeData> previous,
) {
  final count = bindings.count(handle);
  final redo = bindings.redoCount(handle);
  final undo = bindings.undoCount(handle);
  if (count < 0 || count > 10000) {
    throw StateError('Nombre d’objets incompatible avec le contrat C.');
  }
  // Editing an existing object creates history without adding an object.
  // The C contract bounds the whole history, including the redo branch.
  if (undo < 0 || redo < 0 || undo + redo > 50000) {
    throw StateError('Nombre de commandes incompatible avec le contrat C.');
  }
  final snapshot = <StrokeData>[];
  final revisions = <int, StrokeData>{};
  final info = calloc<_EpStrokeInfo>();
  Pointer<_EpObjectStyle> style = nullptr;
  Pointer<_EpObjectExtra> extra = nullptr;
  Pointer<_EpObjectLook> lookBuffer = nullptr;
  Pointer<Size> markPoints = nullptr;
  Pointer<Size> holePoints = nullptr;
  try {
    style = calloc<_EpObjectStyle>();
    extra = calloc<_EpObjectExtra>();
    lookBuffer = calloc<_EpObjectLook>();
    markPoints = calloc<Size>();
    holePoints = calloc<Size>();
    for (var index = 0; index < count; index++) {
      final revision = bindings.objectRevision(handle, index);
      if (revision == 0 || revisions.containsKey(revision)) {
        throw StateError('Révision d’objet incompatible avec le contrat C.');
      }
      final cached = previous[revision];
      if (cached != null) {
        snapshot.add(cached);
        revisions[revision] = cached;
        continue;
      }
      if (bindings.info(handle, index, info) != 0) {
        throw StateError('Impossible de lire le trait $index.');
      }
      if (bindings.style(handle, index, style) != 0 ||
          style.ref.kind < 0 ||
          style.ref.kind >= VectorKind.values.length ||
          style.ref.fillEnabled < 0 ||
          style.ref.fillEnabled > 1) {
        throw StateError('Style incompatible avec le contrat C.');
      }
      final length = info.ref.pointCount;
      if (length < 1 || length > 100000) {
        throw StateError('Nombre de points incompatible avec le contrat C.');
      }
      final kind = VectorKind.values[style.ref.kind];
      final described = bindings.objectExtra(handle, index, extra) == 0;
      // A stamp of one's own carries its drawing, as a text its letters.
      final ownStamp =
          kind == VectorKind.stamp && extra.ref.param == ownStampParam;
      if (!described ||
          extra.ref.layer < 0 ||
          extra.ref.layer >= maxLayers ||
          extra.ref.textBytes < 0 ||
          extra.ref.textBytes > (ownStamp ? maxStampDrawing : maxTextBytes) ||
          (kind == VectorKind.text || ownStamp) != (extra.ref.textBytes > 0) ||
          (kind.isBoxObject && length != 2) ||
          (kind == VectorKind.contour && length < 3) ||
          (style.ref.fillEnabled == 1 && !kind.canFill)) {
        throw StateError('Élément incompatible avec le contrat C.');
      }
      String? text;
      if (extra.ref.textBytes > 0) {
        final bytes = calloc<Uint8>(extra.ref.textBytes);
        try {
          if (bindings.copyObjectText(
                handle,
                index,
                bytes,
                extra.ref.textBytes,
              ) !=
              extra.ref.textBytes) {
            throw StateError('Copie de texte incomplète.');
          }
          // The core validated this UTF-8: a malformed sequence is a defect.
          text = _decodeText(bytes.asTypedList(extra.ref.textBytes));
        } finally {
          calloc.free(bytes);
        }
      }
      final points = calloc<_EpPoint>(length);
      try {
        if (bindings.copyPoints(handle, index, points, length) != length) {
          throw StateError('Copie de points incomplète.');
        }
        // One block, as the core holds them: two floats a point.
        final coordinates = Float32List(length * 2)
          ..setAll(0, points.cast<Float>().asTypedList(length * 2));
        if (bindings.objectLook(handle, index, lookBuffer) != 0) {
          throw StateError('Impossible de lire l’allure de l’objet $index.');
        }
        final look = _readLook(lookBuffer.ref);
        if (look == null ||
            (look.tool != BrushTool.round && kind != VectorKind.stroke) ||
            (look.hasGradient && style.ref.fillEnabled != 1)) {
          throw StateError('Allure incompatible avec le contrat C.');
        }
        snapshot.add(
          StrokeData(
            DocumentPoints.adopt(coordinates),
            info.ref.rgb,
            info.ref.width,
            kind: kind,
            fillRgb: style.ref.fillEnabled == 0 ? null : style.ref.fillRgb,
            layer: extra.ref.layer,
            text: ownStamp ? null : text,
            stamp: ownStamp
                ? ownStampNumber(text!)
                : kind == VectorKind.stamp
                ? extra.ref.param
                : null,
            look: look,
            pressures: kind == VectorKind.stroke
                ? _readPressures(bindings, handle, index, length)
                : null,
            rings: kind == VectorKind.contour
                ? _readRings(bindings, handle, index, length)
                : null,
            font: kind == VectorKind.text ? extra.ref.param : 0,
            marks: kind == VectorKind.stroke
                ? _readMarks(bindings, handle, index, markPoints)
                : null,
            holes: _readHoles(bindings, handle, index, holePoints),
          ),
        );
        revisions[revision] = snapshot.last;
      } finally {
        calloc.free(points);
      }
    }
  } finally {
    calloc.free(info);
    calloc.free(style);
    calloc.free(extra);
    calloc.free(lookBuffer);
    calloc.free(markPoints);
    calloc.free(holePoints);
  }
  // The small layer table is read after every change: visibility and order
  // are not object revisions.
  final layerCount = bindings.layerCount(handle);
  if (layerCount < 1 || layerCount > maxLayers) {
    throw StateError('Nombre de calques incompatible avec le contrat C.');
  }
  final layers = <LayerData>[];
  final layerInfo = calloc<_EpLayerInfo>();
  try {
    for (var position = 0; position < layerCount; position++) {
      // Beside the layer's description, whose layout has no room for it.
      final locked = bindings.layerLocked(handle, position);
      if (bindings.layerInfo(handle, position, layerInfo) != 0 ||
          layerInfo.ref.id < 0 ||
          layerInfo.ref.id >= maxLayers ||
          layerInfo.ref.visible < 0 ||
          layerInfo.ref.visible > 1 ||
          (locked != 0 && locked != 1) ||
          layers.any((layer) => layer.id == layerInfo.ref.id)) {
        throw StateError('Calque incompatible avec le contrat C.');
      }
      layers.add(
        LayerData(
          id: layerInfo.ref.id,
          visible: layerInfo.ref.visible == 1,
          objectCount: layerInfo.ref.objectCount,
          locked: locked == 1,
        ),
      );
    }
  } finally {
    calloc.free(layerInfo);
  }
  final activeLayer = bindings.activeLayer(handle);
  // New objects go to the active layer: a locked one never is.
  if (!layers.any((layer) => layer.id == activeLayer && !layer.locked)) {
    throw StateError('Calque actif incompatible avec le contrat C.');
  }
  // One bucket per layer keeps this linear in the number of objects.
  final buckets = {for (final layer in layers) layer.id: <int>[]};
  for (var index = 0; index < snapshot.length; index++) {
    final bucket = buckets[snapshot[index].layer];
    if (bucket == null) {
      throw StateError('Élément sur un calque inconnu.');
    }
    bucket.add(index);
  }
  final paintOrder = <int>[
    for (final layer in layers)
      if (layer.visible) ...buckets[layer.id]!,
  ];
  final paperRgb = bindings.paperColor(handle);
  if (paperRgb < 0 || paperRgb > 0xffffff) {
    throw StateError('Couleur de feuille incompatible avec le contrat C.');
  }
  return _DocumentCache(
    List.unmodifiable(snapshot),
    Map.unmodifiable(revisions),
    undo,
    redo,
    List.unmodifiable(layers),
    List.unmodifiable(paintOrder),
    activeLayer,
    paperRgb,
  );
}

Uint8List? _readPressures(
  _Bindings bindings,
  Pointer<_EpDocument> handle,
  int index,
  int length,
) {
  final count = bindings.objectPressureCount(handle, index);
  if (count == 0) return null;
  if (count != length) {
    throw StateError('Pressions incompatibles avec le contrat C.');
  }
  final buffer = calloc<Uint8>(count);
  try {
    if (bindings.copyPressures(handle, index, buffer, count) != count) {
      throw StateError('Copie de pressions incomplète.');
    }
    return Uint8List.fromList(buffer.asTypedList(count));
  } finally {
    calloc.free(buffer);
  }
}

Uint32List? _readRings(
  _Bindings bindings,
  Pointer<_EpDocument> handle,
  int index,
  int length,
) {
  final count = bindings.objectRingCount(handle, index);
  if (count == 0) return null;
  if (count < 2 || count > 4096) {
    throw StateError('Anneaux incompatibles avec le contrat C.');
  }
  final buffer = calloc<Uint32>(count);
  try {
    if (bindings.copyRings(handle, index, buffer, count) != count) {
      throw StateError('Copie d’anneaux incomplète.');
    }
    final rings = Uint32List.fromList(buffer.asTypedList(count));
    var total = 0;
    for (final ring in rings) {
      if (ring < 3) throw StateError('Anneau incompatible avec le contrat C.');
      total += ring;
    }
    if (total != length) {
      throw StateError('Anneaux incompatibles avec le contrat C.');
    }
    return rings;
  } finally {
    calloc.free(buffer);
  }
}

ObjectMarks? _readMarks(
  _Bindings bindings,
  Pointer<_EpDocument> handle,
  int index,
  Pointer<Size> pointCount,
) {
  final count = bindings.objectMarkCount(handle, index, pointCount);
  if (count == 0) return null;
  return _copyMarks(count, pointCount.value, (marks, points) {
    return bindings.copyObjectMarks(
      handle,
      index,
      marks,
      count,
      points,
      pointCount.value,
    );
  });
}

// Copies marks the core writes into buffers of the given sizes.
/// A trait being drawn, as the core keeps it while it grows (Color 1.4):
/// each sample of the pointer sends its new points alone, and the marks of
/// its new segments are made without going over the others — those that
/// [RustDocument.strokeMarks] gives for all the points. [dispose] releases
/// it; a trait that is finished or abandoned is disposed of by the studio.
final class RustLiveStroke {
  RustLiveStroke._(this._bindings, this._handle, this.pressed);

  final _Bindings _bindings;
  Pointer<_EpLiveStroke> _handle;

  /// Whether each point comes with a pressure.
  final bool pressed;

  /// How many points the core has.
  int get length => _length;
  int _length = 0;

  /// Sends the points of [points] from [length] on, and their pressures for
  /// a trait drawn with them. False when the core refused them (none is then
  /// kept): the trait is then marked without it.
  bool addFrom(List<DocumentPoint> points, [List<int>? pressures]) {
    if (_handle == nullptr) return false;
    final count = points.length - _length;
    if (count <= 0) return count == 0;
    if (pressed && (pressures == null || pressures.length < points.length)) {
      return false;
    }
    final input = calloc<_EpPoint>(count);
    Pointer<Uint8> levels = nullptr;
    try {
      for (var i = 0; i < count; i++) {
        input[i].x = points[_length + i].x;
        input[i].y = points[_length + i].y;
      }
      if (pressed) {
        levels = calloc<Uint8>(count);
        final bytes = levels.asTypedList(count);
        for (var i = 0; i < count; i++) {
          bytes[i] = pressures![_length + i];
        }
      }
      if (_bindings.liveStrokeAdd(_handle, input, levels, count) != 0) {
        return false;
      }
      _length += count;
      return true;
    } finally {
      calloc.free(levels);
      calloc.free(input);
    }
  }

  /// The marks of the trait from its segment [from] on.
  ObjectMarks? marks(int from) {
    if (_handle == nullptr || _length == 0) return null;
    final needed = calloc<Size>(2);
    try {
      int call(
        Pointer<_EpMark> marks,
        int markRoom,
        Pointer<_EpPoint> out,
        int pointRoom,
      ) => _bindings.liveStrokeMarks(
        _handle,
        from,
        marks,
        markRoom,
        out,
        pointRoom,
        needed,
        needed + 1,
      );
      final first = call(nullptr, 0, nullptr, 0);
      if (first == -2) throw const RustCoreException('les marques', -2);
      final (markCount, pointCount) = (needed[0], needed[1]);
      if (markCount == 0) return ObjectMarks.empty;
      return _copyMarks(
        markCount,
        pointCount,
        (marks, out) => call(marks, markCount, out, pointCount),
      );
    } finally {
      calloc.free(needed);
    }
  }

  void dispose() {
    if (_handle == nullptr) return;
    _bindings.liveStrokeFree(_handle);
    _handle = nullptr;
  }
}

ObjectMarks _copyMarks(
  int count,
  int pointCount,
  int Function(Pointer<_EpMark> marks, Pointer<_EpPoint> points) write,
) {
  if (count < 0 ||
      count > 400000 ||
      pointCount < count ||
      pointCount > 2000000) {
    throw StateError('Marques incompatibles avec le contrat C.');
  }
  final marks = calloc<_EpMark>(count);
  final points = calloc<_EpPoint>(pointCount);
  try {
    final status = write(marks, points);
    if (status == -2) throw const RustCoreException('les marques', -2);
    if (status != 0) throw StateError('Copie de marques incomplète.');
    final shapes = Uint32List(count);
    final rgbs = Uint32List(count);
    final alphas = Uint32List(count);
    final groups = Uint32List(count);
    final firsts = Uint32List(count);
    final counts = Uint32List(count);
    final radii = Float32List(count);
    for (var i = 0; i < count; i++) {
      final mark = marks[i];
      if (mark.shape > 1 ||
          mark.first + mark.count > pointCount ||
          mark.count < 1 ||
          mark.alpha < 1 ||
          mark.alpha > 255) {
        throw StateError('Marque incompatible avec le contrat C.');
      }
      shapes[i] = mark.shape;
      rgbs[i] = mark.rgb;
      alphas[i] = mark.alpha;
      groups[i] = mark.group;
      firsts[i] = mark.first;
      counts[i] = mark.count;
      radii[i] = mark.radius;
    }
    return ObjectMarks(
      shapes: shapes,
      rgbs: rgbs,
      alphas: alphas,
      groups: groups,
      firsts: firsts,
      counts: counts,
      radii: radii,
      points: Float32List.fromList(
        points.cast<Float>().asTypedList(pointCount * 2),
      ),
    );
  } finally {
    calloc.free(marks);
    calloc.free(points);
  }
}

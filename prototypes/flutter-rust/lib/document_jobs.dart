// SPDX-License-Identifier: MIT
// What is done with a drawing in another isolate, or bit by bit: reading a
// file, writing one, exporting, the animated picture of the film.
part of 'rust_document.dart';

/// How far [keepOnDisk] goes.
enum DiskSync {
  /// A save the person asked for: to the disk itself (F_FULLFSYNC on Apple
  /// systems, fsync elsewhere).
  full,

  /// The recovery copy: in order only, much cheaper (F_BARRIERFSYNC on
  /// Apple systems, fsync elsewhere).
  ordered,
}

/// Asks the core to put [path], a file just written or the folder where one
/// was just named, on permanent storage (ep_sync_path), with [bindings].
/// True when done. Never throws, even with a core older than the function:
/// the file is written either way. Blocks for as long as the disk takes:
/// call it away from the interface.
bool _syncPath(_Bindings bindings, String path, DiskSync how) {
  Pointer<Utf8> native = nullptr;
  try {
    native = path.toNativeUtf8(allocator: calloc);
    return bindings.syncPath(native, how == DiskSync.full ? 1 : 0) == 0;
  } catch (_) {
    // A core without ep_sync_path, or no memory for the path: not synced.
    return false;
  } finally {
    if (native != nullptr) calloc.free(native);
  }
}

/// [_syncPath] in an isolate of its own, so that the interface never waits
/// for the disk. Never throws: the file is written either way, and this
/// only makes a power cut less likely to take it. False when it could not be
/// done, the core included.
Future<bool> keepOnDisk(
  String path,
  DiskSync how, {
  String? libraryPath,
}) async {
  try {
    final library = libraryPath ?? RustDocument.defaultLibraryPath;
    return await Isolate.run(
      () => _syncPath(_Bindings(openCoreLibrary(library), library), path, how),
    );
  } catch (_) {
    return false;
  }
}

typedef _ProjectFileRequest = ({
  String libraryPath,
  int address,
  String temporaryPath,
});

// Top-level scope captures only a sendable record, never the mutable document,
// the store, its callbacks or a large Dart buffer from the calling isolate.
Future<int> _runProjectFileWorker(_ProjectFileRequest request) =>
    Isolate.run(() => _prepareProjectFile(request));

Future<int> _prepareProjectFile(_ProjectFileRequest request) async {
  final bindings = _Bindings(
    openCoreLibrary(request.libraryPath),
    request.libraryPath,
  );
  final snapshot = Pointer<_EpExportSnapshot>.fromAddress(request.address);
  final bound = bindings.snapshotProjectBound(snapshot);
  if (bound < 36 || bound > 2 * maxProjectBytes) {
    throw StateError('Taille du projet incompatible avec le contrat C.');
  }
  final temporary = File(request.temporaryPath);
  Pointer<Uint8> bytes = nullptr;
  Pointer<Size> written = nullptr;
  var size = 0;
  RandomAccessFile? handle;
  var created = false;
  Object? failure;
  StackTrace? failureStack;
  final cleanupErrors = <Object>[];
  try {
    bytes = calloc<Uint8>(bound);
    written = calloc<Size>();
    // The copy of recovery is written again and again while the child
    // draws: compressed at the quickest level of DEFLATE (2), about six times
    // quicker than Enregistrer's for points drawn by a hand, hardly larger
    // (Color 1.4, lot A).
    final status = bindings.snapshotWriteProject(
      snapshot,
      bytes,
      bound,
      2,
      written,
    );
    if (status != 0) {
      throw RustCoreException('la copie de récupération', status);
    }
    size = written.value;
    if (size < 36 || size > bound) {
      throw StateError('Taille du projet incompatible avec le contrat C.');
    }
    await temporary.parent.create(recursive: true);
    await temporary.create(exclusive: true);
    created = true;
    handle = await temporary.open(mode: FileMode.writeOnly);
    await handle.writeFrom(bytes.asTypedList(size));
    await handle.flush();
    // Dart's flush is a plain fsync: on Apple systems the copy could still
    // reach the disk after its new name. A barrier keeps the order, the old
    // copy or the new one surviving a power cut. Best effort.
    if (Platform.isIOS || Platform.isMacOS) {
      _syncPath(bindings, temporary.path, DiskSync.ordered);
    }
  } catch (error, stack) {
    failure = error;
    failureStack = stack;
  } finally {
    if (handle != null) {
      try {
        await handle.close();
      } catch (error, stack) {
        if (failure == null) {
          failure = error;
          failureStack = stack;
        } else {
          cleanupErrors.add(error);
        }
      }
    }
    calloc.free(bytes);
    calloc.free(written);
    if (failure != null && created) {
      try {
        await temporary.delete();
      } catch (error) {
        cleanupErrors.add(error);
      }
    }
  }
  if (failure != null) {
    Error.throwWithStackTrace(
      cleanupErrors.isEmpty
          ? failure
          : FileOperationCleanupException(failure, cleanupErrors),
      failureStack!,
    );
  }
  return size;
}

typedef _ExportRequest = ({String path, int address, bool svg});

// Isolate closure deliberately lives in this small top-level scope. It captures
// only a sendable record, never a RustDocument, native binding or live pointer.
Future<TransferableTypedData> _runExportWorker(_ExportRequest request) =>
    Isolate.run(() => _serializeExportSnapshot(request));

TransferableTypedData _serializeExportSnapshot(_ExportRequest request) {
  final bindings = _Bindings(openCoreLibrary(request.path), request.path);
  final snapshot = Pointer<_EpExportSnapshot>.fromAddress(request.address);
  if (request.svg) {
    final text = bindings.snapshotSvg(snapshot);
    if (text == nullptr) {
      throw StateError('Le cœur n’a pas pu préparer le SVG.');
    }
    try {
      final length = text.length;
      // Same conservative bound as the native serializer's checked reserve:
      // points, objects, layer groups, escaped characters, text lines and the
      // catalogue markup of stamps (well below 32 KiB each).
      const vectorBound =
          1000000 * 128 +
          10000 * 256 +
          512 +
          maxLayers * 64 +
          (1 << 20) * 6 +
          10000 * (256 + maxTextLines * 96) +
          10000 * 32768;
      const imageBound = ((maxBackgroundBytes + 2) ~/ 3) * 4 + 256;
      if (length < 1 || length > vectorBound + imageBound) {
        throw StateError('Taille SVG incompatible avec le contrat C.');
      }
      return TransferableTypedData.fromList([
        text.cast<Uint8>().asTypedList(length),
      ]);
    } finally {
      bindings.freeString(text);
    }
  }
  final bound = bindings.snapshotProjectBound(snapshot);
  if (bound < 36 || bound > 2 * maxProjectBytes) {
    throw StateError('Taille du projet incompatible avec le contrat C.');
  }
  final bytes = calloc<Uint8>(bound);
  final written = calloc<Size>();
  try {
    final status = bindings.snapshotWriteProject(
      snapshot,
      bytes,
      bound,
      1,
      written,
    );
    if (status != 0) throw RustCoreException('la copie du projet', status);
    final size = written.value;
    if (size < 36 || size > bound) {
      throw StateError('Taille du projet incompatible avec le contrat C.');
    }
    return TransferableTypedData.fromList([bytes.asTypedList(size)]);
  } finally {
    calloc.free(written);
    calloc.free(bytes);
  }
}

/// A film being made by the core, as an animated GIF. [dispose] it in every
/// case.
final class GifFilm {
  GifFilm._(this._bindings, this._film, this._length)
    : _picture = malloc<Uint8>(_length);

  final _Bindings _bindings;
  Pointer<Void> _film;
  final int _length;

  /// Where each picture goes on its way to the core: one place for all.
  final Pointer<Uint8> _picture;

  void _take(Uint8List rgba) {
    if (_film == nullptr) throw StateError('Le film est terminé.');
    if (rgba.length != _length) {
      throw ArgumentError('Image de film de mauvaise taille.');
    }
    _picture.asTypedList(_length).setAll(0, rgba);
  }

  /// The palette of the film will have the colours of this picture. Only
  /// before the first one is added.
  void learn(Uint8List rgba) {
    _take(rgba);
    final answer = _bindings.filmLearn(_film, _picture, _length);
    if (answer != 0) throw RustCoreException('cette image du film', answer);
  }

  /// The next picture, and how long it stays: at least two hundredths of a
  /// second, the unit of the format.
  void add(Uint8List rgba, Duration stays) {
    _take(rgba);
    final hundredths = (stays.inMilliseconds / 10).round().clamp(2, 6000);
    final answer = _bindings.filmAdd(_film, _picture, _length, hundredths);
    if (answer != 0) throw RustCoreException('cette image du film', answer);
  }

  /// The bytes of the finished film.
  Uint8List finish() {
    if (_film == nullptr) throw StateError('Le film est terminé.');
    final size = _bindings.filmFinish(_film);
    if (size == 0) throw StateError('Le film n’a aucune image.');
    final bytes = malloc<Uint8>(size);
    try {
      if (_bindings.filmCopy(_film, bytes, size) != size) {
        throw StateError('Le cœur n’a pas rendu le film.');
      }
      return Uint8List.fromList(bytes.asTypedList(size));
    } finally {
      malloc.free(bytes);
    }
  }

  void dispose() {
    if (_film == nullptr) return;
    _bindings.filmFree(_film);
    _film = nullptr;
    malloc.free(_picture);
  }
}

/// Owns one unadopted candidate; the background may be consumed once for decode.
/// Disposing or taking the document is explicit. There is no native finalizer.
final class PreparedProject {
  PreparedProject._(this._document, this._background);
  RustDocument? _document;
  TransferableTypedData? _background;
  bool _backgroundTaken = false;

  RustDocument get document =>
      _document ??
      (throw StateError('Le projet préparé a déjà été consommé ou libéré.'));

  TransferableTypedData? takeBackground() {
    document; // Check that this preparation is still owned.
    if (_backgroundTaken) throw StateError('Le fond a déjà été consommé.');
    _backgroundTaken = true;
    final result = _background;
    _background = null;
    return result;
  }

  RustDocument takeDocument() {
    final result = document;
    _document = null;
    _background = null;
    return result;
  }

  void dispose() {
    _document?.dispose();
    _document = null;
    _background = null;
  }
}

final class _ProjectLoadRequest {
  const _ProjectLoadRequest(
    this.libraryPath,
    this.address,
    this.projectPath,
    this.input,
  );
  final String libraryPath;
  final int address;
  final String? projectPath;
  final TransferableTypedData? input;
}

final class _ProjectLoadResult {
  const _ProjectLoadResult(
    this.width,
    this.height,
    this.cache,
    this.backgroundInfo,
    this.background,
  );
  final int width;
  final int height;
  final _DocumentCache cache;
  final BackgroundInfo? backgroundInfo;
  final TransferableTypedData? background;
}

Future<void> _projectLoadWorker(
  BorrowedJobInvocation<_ProjectLoadRequest> invocation,
) async {
  Object result;
  try {
    result = BorrowedJobValue(await _loadProjectInWorker(invocation.request));
  } catch (error, stack) {
    result = BorrowedJobFailure(error, stack);
  }
  // Every native/input-file cleanup is finished before this terminal call.
  // If transmission itself throws, onError plus onExit still release the owner.
  Isolate.exit(invocation.resultPort, result);
}

Future<_ProjectLoadResult> _loadProjectInWorker(
  _ProjectLoadRequest request,
) async {
  final bindings = _Bindings(
    openCoreLibrary(request.libraryPath),
    request.libraryPath,
  );
  final candidate = Pointer<_EpDocument>.fromAddress(request.address);
  final bytes = request.input != null
      ? request.input!.materialize().asUint8List()
      : await readBoundedBytes(
          request.projectPath!,
          maximumBytes: maxProjectBytes,
          tooLargeMessage: 'Le projet dépasse la taille autorisée.',
        );
  if (bytes.length < 36 || bytes.length > maxProjectBytes) {
    throw const FormatException('La taille de ce projet Color est invalide.');
  }
  final input = calloc<Uint8>(bytes.length);
  try {
    input.asTypedList(bytes.length).setAll(0, bytes);
    final status = bindings.loadProject(candidate, input, bytes.length);
    if (status == -2) {
      throw const RustCoreException('l’ouverture du projet', -2);
    }
    if (status != 0) throw _projectRefusal(bytes);
  } finally {
    calloc.free(input);
  }
  final width = bindings.width(candidate);
  final height = bindings.height(candidate);
  if (width < 1 || width > 16384 || height < 1 || height > 16384) {
    throw StateError('Dimensions du projet incompatibles avec le contrat C.');
  }
  final cache = _readDocumentCache(bindings, candidate, const {});
  final info = calloc<_EpBackgroundInfo>();
  try {
    final status = bindings.backgroundInfo(candidate, info);
    if (status == 0) {
      return _ProjectLoadResult(width, height, cache, null, null);
    }
    if (status != 1) {
      throw RustCoreException('la lecture des informations du fond', status);
    }
    final value = info.ref;
    if (value.width != width ||
        value.height != height ||
        width > maxBackgroundDimension ||
        height > maxBackgroundDimension ||
        width * height > maxBackgroundPixels ||
        value.byteCount < 57 ||
        value.byteCount > maxBackgroundBytes) {
      throw StateError('Le fond du projet viole le contrat C.');
    }
    final backgroundInfo = BackgroundInfo(
      width: width,
      height: height,
      byteCount: value.byteCount,
    );
    final output = calloc<Uint8>(value.byteCount);
    try {
      final copied = bindings.copyBackgroundPng(
        candidate,
        output,
        value.byteCount,
      );
      if (copied != value.byteCount) {
        throw StateError('Le cœur n’a pas copié le fond complet.');
      }
      // Build the transferable in the worker, directly from the native copy.
      // No intermediate full Dart PNG or preparation copy on the UI isolate.
      final background = TransferableTypedData.fromList([
        output.asTypedList(copied),
      ]);
      return _ProjectLoadResult(
        width,
        height,
        cache,
        backgroundInfo,
        background,
      );
    } finally {
      calloc.free(output);
    }
  } finally {
    calloc.free(info);
  }
}

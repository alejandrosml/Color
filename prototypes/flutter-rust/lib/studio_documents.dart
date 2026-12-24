// SPDX-License-Identifier: MIT
// The studio and its files (cut out of main.dart in Color 1.5, line for
// line): the recovery copy, a new sheet, what is opened and saved, « Mes
// dessins », what is exported and printed, and the way out.
//
// It holds the drawing and what is known of its file. Everything else — the
// gestures, the tools, the view, what the studio shows — is in main.dart,
// which this part reaches only through the members declared below.
part of 'main.dart';

abstract class _StudioDocuments extends State<DrawingStudio> {
  RustDocument? _document;
  ui.Image? _backgroundImage;
  StudioProblem? _startupError;
  List<RenderedElement> _strokes = const [];

  // The drawing was saved a moment ago: « Enregistrer » shows a tick.
  bool _savedJustNow = false;
  Timer? _savedTimer;
  int _revision = 0;
  int _documentRevision = 0;

  // The revision whose recovery copy going out of sight last asked for.
  int? _hiddenRevision;
  DocumentSaveState? _saveState;
  bool get _dirty => _saveState?.isDirty ?? false;
  bool _busy = true;
  String? _busyLabel;
  int _successfulSaves = 0;
  String? get _currentPath => _saveState?.path;
  ProjectStorage? _storage;
  // « Mes dessins »; null when its private folder is not available.
  GalleryStorage? _gallery;
  // Where a drawing reopened from the album's copy was saved before: the
  // save panel starts there. Never written without the user's choice.
  String? _saveSuggestion;
  // Cards being made for saves that are already done. Quitting and the
  // album's dialog give them a moment; nothing else waits for them.
  final _cardsInProgress = <Future<void>>{};
  late final RecoveryScheduler _recoveryScheduler;
  int _recoveryGeneration = 0;
  bool _recoveryWarningShown = false;
  bool _confirmationOpen = false;

  // --- What the rest of the studio gives to this part ---------------------

  StudioOptions get _options;
  set _status(String Function() said);

  /// Whether a dialog may open now: nothing is being drawn, nor moved, nor
  /// asked.
  bool get _dialogAllowed;

  /// Whether a pointer draws at this moment.
  bool get _drawing;
  void _finishStroke();
  void _settleLatch();
  void _forgetInk();

  /// Another drawing takes the sheet: nothing chosen nor held in the one of
  /// before, and the sheet shown whole.
  void _leaveSheet();
  bool _followVisibleLayer(RustDocument document);
  void _releaseBusy();
  Future<T?> _guardedDialog<T>(Future<T?> Function() show);
  void _error(Object error, {String? message});
  void _showProblem(StudioProblem problem);
  void _sound(StudioSound sound);
  void _react();
  void _seenOnPaper();

  // --- The files -----------------------------------------------------------

  // Nothing to take up again, as main() found before the first image: the
  // studio is ready at once (studio_start.dart).
  void _startReady(StudioStart start) {
    _storage = start.storage;
    _gallery = start.gallery;
    _busy = false;
    _status = () => tr('Nouvelle feuille · récupération locale prête.');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _listenToSystem();
      unawaited(start.storage.tidy());
    });
  }

  // What waits for the studio to be ready.
  void _listenToSystem() {
    if (_gallery?.own != null) {
      _adoptTimer = Timer(_adoptAfter, () => unawaited(_adoptDrawings()));
    }
    // What the system asked to open meanwhile comes after the question
    // of the recovery copy, never in its place.
    _requests = widget.openRequests().listen(_openWhenFree);
  }

  Future<void> _initializeRecovery() async {
    if (_document == null) return;
    try {
      _gallery = widget.gallery;
      if (widget.recoveryStorage == null) {
        final support = (await applicationSupportFolder()).path;
        _storage = StudioStart.recoveryIn(support);
        _gallery ??= await StudioStart.galleryIn(support, widget.files);
      } else {
        _storage = widget.recoveryStorage;
      }
      final PreparedProject? prepared;
      try {
        prepared = await _storage!.readPreparedRecovery();
      } on NewerProjectException {
        rethrow;
      } on FormatException catch (error) {
        await _recoverDamaged(error);
        return;
      }
      if (prepared != null) {
        final recovered = prepared.document;
        ui.Image? recoveredBackground;
        try {
          if (!mounted) return;
          recoveredBackground = await _decodePreparedBackground(prepared);
          if (!mounted) return;
          // What the child made: a page that nobody coloured counts none.
          final restore = await showRecoveryDialog(
            context,
            count: recovered.madeCount,
          );
          if (!mounted) return;
          if (restore) {
            _replaceDocument(
              recovered,
              null,
              background: recoveredBackground,
              dirty: true,
              status: () => tr(
                'Dessin récupéré · enregistre-le pour choisir son emplacement.',
              ),
            );
            prepared.takeDocument();
            recoveredBackground = null;
          } else {
            await _clearRecovery();
            if (mounted) {
              setState(() {
                _status = () =>
                    tr('Nouvelle feuille · récupération locale prête.');
              });
            }
          }
        } finally {
          recoveredBackground?.dispose();
          prepared.dispose();
        }
      } else if (mounted) {
        setState(() {
          _status = () => tr('Nouvelle feuille · récupération locale prête.');
        });
      }
    } catch (error) {
      // Preserve a recovery file that is out of reach, or of a newer Color:
      // do not overwrite it with a blank drawing.
      _storage = null;
      if (mounted) {
        setState(() {
          _status = () => tr(
            'Récupération indisponible · enregistre régulièrement ton dessin.',
          );
        });
        _error(
          error,
          message: error is NewerProjectException
              ? tr(
                  'La copie de récupération vient d’une version plus récente de Color : elle est conservée telle quelle. Enregistre régulièrement ton dessin.',
                )
              : tr(
                  'La récupération n’est pas disponible pour le moment. Enregistre régulièrement ton dessin.',
                ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
        _listenToSystem();
      }
    }
  }

  /// A recovery copy that does not read (Color 1.4.1): what is intact of it
  /// is offered, as for a damaged drawing, and the file goes aside. Until
  /// then it stayed in the way: the same message at each start, and no
  /// drawing protected any more.
  Future<void> _recoverDamaged(FormatException error) async {
    final storage = _storage!;
    DamagedProjectRescue? rescue;
    ui.Image? background;
    try {
      var partial = false;
      try {
        final bytes = await storage.readRecovery();
        rescue = bytes == null ? null : RustDocument.fromDamagedProject(bytes);
        if (rescue != null) {
          background = await _rescuedBackground(rescue);
          partial =
              rescue.lostLayers != 0 || (background == null && rescue.hadImage);
          if (rescue.document.madeCount == 0 && background == null) {
            rescue.document.dispose();
            rescue = null;
          }
        }
      } on FormatException {
        // Beyond the size of any drawing: nothing to offer.
      }
      if (!mounted) return;
      final found = rescue;
      final restore =
          found != null &&
          await showRecoveryDialog(context, count: found.document.madeCount);
      if (!mounted) return;
      if (found != null && !restore) {
        await _clearRecovery();
      } else {
        await storage.setRecoveryAside();
      }
      if (!mounted) return;
      if (restore) {
        _replaceDocument(
          found.document,
          null,
          background: background,
          dirty: true,
          status: () => tr(
            'Dessin récupéré · enregistre-le pour choisir son emplacement.',
          ),
        );
        rescue = null;
        background = null;
        _scheduleRecovery();
        if (partial) _showProblem(StudioProblem.notice(_rescuedStatus));
        return;
      }
      setState(() {
        _status = () => tr('Nouvelle feuille · récupération locale prête.');
      });
      if (found == null) {
        _error(
          error,
          message: tr(
            'La copie de récupération était abîmée et n’a pas pu être lue. Color l’a mise de côté : ton prochain dessin est de nouveau protégé.',
          ),
        );
      }
    } finally {
      background?.dispose();
      rescue?.document.dispose();
    }
  }

  // Longer for a larger drawing, which each copy writes whole.
  Duration _recoveryDelay() {
    try {
      return recoveryDelayFor(_document?.projectByteLength ?? 0);
    } catch (_) {
      return recoveryDelayFor(0);
    }
  }

  void _scheduleRecovery() {
    if (_storage == null) {
      if (_dirty) {
        _status = () => tr(
          'Modifications non enregistrées · récupération locale indisponible.',
        );
      }
      return;
    }
    _recoveryScheduler.request();
  }

  Future<void> _writeRecovery() async {
    if (_document == null || _storage == null) return;
    final document = _document!;
    final storage = _storage!;
    final generation = _recoveryGeneration;
    final revision = _documentRevision;
    bool belongsToCurrentDocument() =>
        mounted &&
        identical(document, _document) &&
        identical(storage, _storage) &&
        generation == _recoveryGeneration;
    try {
      if (!_dirty) {
        // This clear is owned by the same single recovery invocation as writes.
        // An edit arriving while it awaits is coalesced behind it, never erased.
        await storage.clearRecovery();
        return;
      }
      final committed = await storage.writeRecoveryDocument(
        document,
        shouldCommit: () => belongsToCurrentDocument() && _dirty,
      );
      if (!committed || !belongsToCurrentDocument() || !_dirty) return;
      if (revision == _documentRevision) {
        _status = () =>
            tr('Copie de récupération à jour · projet à enregistrer.');
      } else {
        // Keep the completed older snapshot, then coalesce the latest edits.
        // The scheduler never keeps an encoded snapshot for every pointer event.
        _scheduleRecovery();
      }
    } catch (error) {
      if (belongsToCurrentDocument()) {
        setState(() {
          _status = _dirty
              ? () =>
                    tr('Récupération non mise à jour · enregistre ton dessin.')
              : () => tr('Ancienne copie de récupération encore présente.');
        });
        if (!_recoveryWarningShown) {
          _recoveryWarningShown = true;
          _error(
            error,
            message: _dirty
                ? tr(
                    'Le dessin reste ouvert, mais sa copie de récupération n’a pas pu être écrite.',
                  )
                : tr(
                    'L’ancienne copie de récupération n’a pas pu être retirée. Le dessin actuel reste ouvert.',
                  ),
          );
        }
      }
    }
  }

  // A tablet or a telephone may end Color without asking once it is out of
  // sight: the trait being drawn is finished and the recovery copy written,
  // so that the drawing is there when Color comes back.
  void _keepWhenHidden() {
    if (!touchFirst || _document == null || !mounted) return;
    _finishStroke();
    // Hidden, then paused, one after the other: one copy serves both.
    if (_dirty && _hiddenRevision != _documentRevision) {
      _hiddenRevision = _documentRevision;
      _scheduleRecovery();
      // Now, not after the pause: the system may end Color before it.
      _recoveryScheduler.flushNow();
    }
  }

  /// The Mac shuts down, or closes the session: no question then. The trait
  /// being drawn is finished and the recovery copy written, which Color
  /// offers at its next start.
  Future<void> _keepForNextStart() async {
    if (_document == null || !mounted) return;
    _finishStroke();
    if (_dirty) _scheduleRecovery();
    await _recoveryScheduler.flushAndWait();
    await _cardsSettled(const Duration(seconds: 2));
  }

  Future<bool> _clearRecovery({bool Function()? stillCurrent}) async {
    final storage = _storage;
    _recoveryGeneration++;
    await _recoveryScheduler.cancelAndWait();
    if (stillCurrent != null && !stillCurrent()) return false;
    await storage?.clearRecovery();
    return stillCurrent?.call() ?? true;
  }

  Future<bool> _confirmProceed() async {
    if (!_dirty) return true;
    if (_confirmationOpen || !mounted) return false;
    _confirmationOpen = true;
    try {
      final choice = await showKeepChangesDialog(
        context,
        exports: _options.exports,
      );
      if (!mounted) return false;
      if (choice == KeepChanges.save) return await _saveCurrent();
      return choice == KeepChanges.discard;
    } finally {
      _confirmationOpen = false;
    }
  }

  // The custom macOS delegate treats its accepted reply as final: it sets
  // terminationApproved and then terminates without consulting Dart again.
  // A framework lifecycle callback is only one observer's vote; another
  // observer may still cancel, so that path must release the busy state.
  Future<AppExitResponse> _requestExit({
    bool finalNativeDecision = false,
  }) async {
    recordNativeDiagnostics('exit-request');
    if (_document == null || _startupError != null) return AppExitResponse.exit;
    if (_busy || _confirmationOpen) return AppExitResponse.cancel;
    _finishStroke();
    setState(() {
      _busy = true;
    });
    var finalNativeExitApproved = false;
    try {
      if (!await _confirmProceed()) return AppExitResponse.cancel;
      await _clearRecovery();
      // The card of a save made in the question, or just before leaving,
      // is given the moment it needs: the program ends with this answer.
      await _cardsSettled(const Duration(seconds: 3));
      finalNativeExitApproved = finalNativeDecision;
      return AppExitResponse.exit;
    } catch (error) {
      _error(error, message: tr('Color n’a pas pu terminer la fermeture.'));
      return AppExitResponse.cancel;
    } finally {
      if (mounted) {
        setState(() {
          // Never admit another edit between final native approval and teardown.
          // Cancellation, failures and overridable framework votes stay usable.
          _busy = finalNativeExitApproved;
        });
      }
    }
  }

  /// « Mon coloriage » (Color 1.5): the drawing, its lines alone, on a sheet
  /// of their own to colour. The drawing itself stays what it is: the page
  /// is another drawing, without a file yet, and the usual question comes
  /// first when the drawing is not saved.
  Future<void> _drawingToPage() async {
    _settleLatch();
    if (!_dialogAllowed) return;
    _finishStroke();
    setState(() {
      _busy = true;
    });
    RustDocument? replacement;
    try {
      replacement = await colouringPageOf(
        _document!,
        background: _backgroundImage,
      );
      if (!mounted) return;
      if (replacement == null) {
        _showProblem(
          StudioProblem.notice(
            tr(
              'Dessine d’abord quelque chose : ton dessin deviendra un coloriage.',
            ),
          ),
        );
        return;
      }
      if (!await _confirmProceed() || !mounted) return;
      await _clearRecovery();
      if (!mounted) return;
      _replaceDocument(replacement, null);
      replacement = null;
      _sound(StudioSound.sheet);
      _react();
    } on PictureTooBusy {
      _showProblem(
        StudioProblem.notice(
          tr(
            'Il y a trop de détails dans ce dessin pour en faire un coloriage.',
          ),
        ),
      );
    } catch (error) {
      _error(error, message: tr('Le coloriage n’a pas pu être préparé.'));
    } finally {
      replacement?.dispose();
      _releaseBusy();
    }
  }

  Future<void> _newDrawing() async {
    _settleLatch();
    if (!_dialogAllowed) return;
    setState(() {
      _busy = true;
    });
    RustDocument? replacement;
    try {
      final choice = await showDialog<NewSheetChoice>(
        context: context,
        builder: (_) =>
            FitDialog(child: NewSheetDialog(pages: ColoringPages.all)),
      );
      if (choice == null || !mounted) return;
      _finishStroke();
      if (!await _confirmProceed() || !mounted) return;
      // A page makes a document of its own, on its locked layers: the sheet
      // starts clean, with no step for « Annuler », which never takes the
      // page away.
      replacement = switch (choice) {
        ColoringPage() => RustDocument.fromPage(choice.id),
        PaperSheet(:final paper) => RustDocument.onPaper(
          width: choice.width,
          height: choice.height,
          paperRgb: paper.rgb,
          pattern: paper.pattern,
        ),
        _ => RustDocument(width: choice.width, height: choice.height),
      };
      await _clearRecovery();
      if (!mounted) return;
      _replaceDocument(replacement, null);
      replacement = null;
      _seenOnPaper();
      _sound(StudioSound.sheet);
      _react();
    } catch (error) {
      _error(
        error,
        message: tr('La nouvelle feuille n’a pas pu être préparée.'),
      );
    } finally {
      replacement?.dispose();
      _releaseBusy();
    }
  }

  /// The background is adopted with the document, after both are validated.
  /// Ownership remains with the caller if this method throws before adoption.
  void _replaceDocument(
    RustDocument replacement,
    String? path, {
    ui.Image? background,
    bool dirty = false,
    String Function()? status,
  }) {
    final strokes = List<RenderedElement>.unmodifiable(
      replacement.strokes.map(RenderedElement.new),
    );
    _followVisibleLayer(replacement);
    final tracking = DocumentSaveState(
      undoCount: replacement.undoCount,
      redoCount: replacement.redoCount,
      initiallyClean: !dirty,
      path: path,
    );
    final old = _document;
    final oldTracking = _saveState;
    final oldBackground = _backgroundImage;
    setState(() {
      _document = replacement;
      _saveSuggestion = null;
      _backgroundImage = background;
      _leaveSheet();
      _strokes = strokes;
      _saveState = tracking;
      _documentRevision++;
      _forgetInk();
      _revision++;
      _status =
          status ??
          (path == null
              ? () => tr('Nouvelle feuille · récupération locale prête.')
              : () => trf('Projet ouvert : {0}', [path]));
    });
    oldTracking?.retire();
    old?.dispose();
    oldBackground?.dispose();
  }

  Future<ui.Image?> _decodePreparedBackground(PreparedProject prepared) async {
    final document = prepared.document;
    final bytes = prepared.takeBackground();
    if (bytes == null) return null;
    final asset = await decodeTransferredCanonicalBackground(bytes);
    try {
      if (asset.width != document.width || asset.height != document.height) {
        throw const FormatException('Le fond ne correspond pas à la feuille.');
      }
      return asset.image.clone();
    } finally {
      asset.dispose();
    }
  }

  Future<void> _importImage() async {
    if (_busy || _confirmationOpen || _document == null) return;
    if (!_options.opensFiles) return;
    _finishStroke();
    setState(() => _busy = true);
    RustDocument? candidate;
    ImportedBackground? asset;
    ui.Image? candidateBackground;
    try {
      final origin = widget.files.offersPhotos
          ? await askImageOrigin(context)
          : ImageOrigin.files;
      if (origin == null || !mounted) return;
      final path = await (origin == ImageOrigin.photos
          ? widget.files.choosePhoto()
          : widget.files.chooseImage());
      if (path == null || !mounted) return;
      setState(() => _busyLabel = tr('Préparation de ton image…'));
      // Present the busy state before starting bounded parsing and decoding.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final bytes = await widget.files.readImage(path);
      if (!mounted) return;
      asset = await normaliseRaster(bytes);
      if (!mounted) return;
      candidate = RustDocument.fromBackgroundPng(asset.pngBytes);
      candidateBackground = asset.image.clone();
      asset.dispose();
      asset = null;
      setState(() => _busyLabel = null);
      if (!await _confirmProceed() || !mounted) return;
      await _clearRecovery();
      if (!mounted) return;
      _replaceDocument(
        candidate,
        null,
        background: candidateBackground,
        dirty: true,
        status: () => tr(
          'Ton image est le fond de la feuille. Dessine par-dessus, puis enregistre ton projet Color.',
        ),
      );
      candidate = null;
      candidateBackground = null;
      _scheduleRecovery();
    } catch (error) {
      _error(
        error,
        message: tr(
          'Cette image n’a pas pu être ouverte. Ton dessin actuel est conservé.',
        ),
      );
    } finally {
      asset?.dispose();
      candidateBackground?.dispose();
      candidate?.dispose();
      _releaseBusy();
    }
  }

  // Cancelled when the studio goes (dispose, in main.dart).
  // ignore: cancel_subscriptions
  StreamSubscription<OpenRequest>? _requests;
  Timer? _requestTimer;

  /// The system asks for a drawing: a double-click on its file, a touch in
  /// Files (Color 1.5). It opens as « Ouvrir » does, whatever the interface
  /// offers, once nothing else holds the studio: a trait being drawn, a
  /// dialog, a save. Of several asked together, the last one opens.
  void _openWhenFree(OpenRequest request) {
    _requestTimer?.cancel();
    if (!mounted) return;
    if (_dialogAllowed) {
      unawaited(_openProject(request: request));
    } else {
      _requestTimer = Timer(
        const Duration(milliseconds: 300),
        () => _openWhenFree(request),
      );
    }
  }

  Future<void> _openProject({OpenRequest? request}) async {
    if (_busy || _confirmationOpen || _document == null) return;
    if (request == null && !_options.opensFiles) return;
    _finishStroke();
    setState(() {
      _busy = true;
    });
    PreparedProject? candidate;
    ui.Image? candidateBackground;
    String? opened;
    var rescued = false;
    try {
      var path = request?.path ?? await widget.files.chooseOpen();
      recordNativeDiagnostics('open-panel-returned');
      if (path == null || !mounted) return;
      opened = path;
      setState(() => _busyLabel = tr('Ouverture de ton dessin…'));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      // Parse a separate document before asking to abandon the current drawing.
      candidate = await widget.files.readPrepared(path);
      if (!mounted) return;
      candidateBackground = await _decodePreparedBackground(candidate);
      if (!mounted) return;
      setState(() => _busyLabel = null);
      final beforeConfirmation = _successfulSaves;
      if (!mounted || !await _confirmProceed() || !mounted) return;
      // Saving in the confirmation may have replaced this very file.
      // Otherwise keep the already validated snapshot, avoiding a second large
      // PNG decode in the common case of opening a clean document.
      if (_successfulSaves != beforeConfirmation) {
        candidate.dispose();
        candidate = null;
        candidateBackground?.dispose();
        candidateBackground = null;
        setState(() => _busyLabel = tr('Ouverture de ton dessin…'));
        candidate = await widget.files.readPrepared(path);
        if (!mounted) return;
        candidateBackground = await _decodePreparedBackground(candidate);
      }
      if (!mounted) return;
      // A file of Color's own folders is not the file of a drawing: Color
      // clears those folders by itself. Its drawing is taken without it,
      // as one that still has to be saved somewhere.
      final own = _inOwnFolder(path);
      // A copy that the system made for Color joins its drawings: it is
      // saved there from now on, and « Mes dessins » shows it.
      if (request?.copy ?? false) {
        path = await widget.files.takeIn(path);
        if (!mounted) return;
      }
      await _clearRecovery();
      if (!mounted) return;
      _replaceDocument(
        candidate.document,
        own ? null : path,
        background: candidateBackground,
        dirty: own,
        status: own ? () => _ownFolderStatus : null,
      );
      candidate.takeDocument();
      candidate = null;
      candidateBackground = null;
      if (own) {
        _scheduleRecovery();
        _showProblem(StudioProblem.notice(_ownFolderStatus));
      }
      if (request?.copy ?? false) unawaited(_adoptDrawings());
      recordNativeDiagnostics('open-applied');
    } catch (error) {
      if (error is FormatException && opened != null && mounted) {
        // A drawing of 1.1 whose end does not check: what is intact may be
        // saved (Color 1.1).
        rescued = await _offerRescue(opened);
        if (rescued) return;
      }
      _error(
        error,
        message: error is NewerProjectException
            ? tr(
                'Ce dessin vient d’une version plus récente de Color. Installe la dernière version pour l’ouvrir. Le dessin actuel est conservé.',
              )
            : tr(
                'Ce projet n’a pas pu être ouvert. Le dessin actuel est conservé.',
              ),
      );
    } finally {
      candidateBackground?.dispose();
      candidate?.dispose();
      if (!rescued) _releaseBusy();
    }
  }

  /// What can be saved of the damaged drawing at [path], offered to the
  /// child: true when it was opened, as a drawing still to be saved under a
  /// name of its own. Releases the busy state when it opens it.
  Future<bool> _offerRescue(String path) async {
    DamagedProjectRescue? rescue;
    ui.Image? background;
    try {
      final bytes = await widget.files.read(path);
      if (!mounted) return false;
      rescue = RustDocument.fromDamagedProject(bytes);
      if (rescue == null) return false;
      final document = rescue.document;
      background = await _rescuedBackground(rescue);
      if (!mounted) return false;
      final lost = [
        if (rescue.lostLayerCount == 1) tr('un calque'),
        if (rescue.lostLayerCount > 1)
          trf('{0} calques', [rescue.lostLayerCount]),
        if (background == null && rescue.hadImage) tr('l’image du fond'),
      ];
      setState(() => _busyLabel = null);
      final open = await showRescueDialog(
        context,
        lost: lost.isEmpty ? null : lost.join(tr(' et ')),
      );
      if (!open || !mounted || !await _confirmProceed() || !mounted) {
        return false;
      }
      await _clearRecovery();
      if (!mounted) return false;
      _replaceDocument(
        document,
        null,
        background: background,
        dirty: true,
        status: () => _rescuedStatus,
      );
      rescue = null;
      background = null;
      _scheduleRecovery();
      _showProblem(StudioProblem.notice(_rescuedStatus));
      _releaseBusy();
      return true;
    } catch (_) {
      return false;
    } finally {
      background?.dispose();
      rescue?.document.dispose();
    }
  }

  /// The image of what was saved of a damaged drawing, decoded; null when it
  /// had none, or when it was lost.
  static Future<ui.Image?> _rescuedBackground(
    DamagedProjectRescue rescue,
  ) async {
    final document = rescue.document;
    final png = rescue.lostImage ? null : document.copyBackgroundPng();
    if (png == null) return null;
    final asset = await decodeCanonicalBackground(png);
    try {
      return asset.width == document.width && asset.height == document.height
          ? asset.image.clone()
          : null;
    } finally {
      asset.dispose();
    }
  }

  static String get _rescuedStatus => tr(
    'Ce qui restait du dessin abîmé est ouvert. Enregistre-le sous un nouveau nom.',
  );

  // Called only while the surrounding operation owns the busy state.
  Future<bool> _saveCurrent({bool saveAs = false}) async {
    final document = _document;
    if (document == null || !mounted) return false;
    final initialRevision = _documentRevision;
    final tracking = _saveState!;
    SaveTicket? ticket;
    _GalleryCard? card;
    final storage = _storage;
    final generation = _recoveryGeneration;
    final previousLabel = _busyLabel;
    bool unchanged() =>
        mounted &&
        identical(document, _document) &&
        identical(tracking, _saveState) &&
        identical(storage, _storage) &&
        initialRevision == _documentRevision;
    void preserveLatest() {
      if (!mounted || !_dirty) return;
      setState(() {
        _status = () => tr('Des modifications restent à enregistrer.');
        _scheduleRecovery();
      });
    }

    try {
      // A cancelled native picker must not allocate an export snapshot.
      final path = !saveAs && _currentPath != null
          ? _currentPath
          : await widget.files.chooseSave(
              currentPath: _currentPath ?? _saveSuggestion,
            );
      recordNativeDiagnostics('save-destination-returned');
      if (path == null || !mounted) return false;
      if (_inOwnFolder(path)) {
        _showProblem(StudioProblem.notice(_reservedFolder));
        return false;
      }
      if (!unchanged() || generation != _recoveryGeneration) {
        preserveLatest();
        return false;
      }
      if (projectExportUsesWorker(document)) {
        setState(() => _busyLabel = tr('Préparation de ton projet…'));
        await WidgetsBinding.instance.endOfFrame;
        if (!unchanged() || generation != _recoveryGeneration) {
          preserveLatest();
          return false;
        }
      }
      // The helper captures before its first await. The revision checked above
      // therefore identifies exactly the bytes handed to the file writer.
      ticket = tracking.beginSave();
      // The picture of the album's card shows exactly these bytes: both are
      // captured here, before the first await.
      card = _gallery == null
          ? null
          : _GalleryCard(
              // What the sheet is painted with, in painting order: nothing
              // is prepared a second time for the picture.
              [for (final index in document.paintOrder) _strokes[index]],
              width: document.width,
              height: document.height,
              // What the child made, never the untouched page.
              count: document.madeCount,
              paperRgb: document.paperRgb,
              background: _backgroundImage?.clone(),
            );
      final bytes = await prepareProjectBytes(document);
      if (!unchanged() || generation != _recoveryGeneration) {
        preserveLatest();
        return false;
      }
      await widget.files.write(path, bytes);
      _successfulSaves++;
      recordNativeDiagnostics('project-written');
      final completion = tracking.completeSave(ticket, path: path);
      if (mounted &&
          identical(tracking, _saveState) &&
          completion != SaveCompletion.ignoredStale) {
        setState(() {
          final shown = widget.files.shownPath(path);
          _status = _dirty
              ? () => tr('Des modifications restent à enregistrer.')
              : () => trf('Projet enregistré : {0}', [shown]);
          _scheduleRecovery();
        });
      }
      // The drawing is saved, and says so. Its card is made afterwards and
      // the save never waits for it: an album that fails costs a card, not
      // a message to the child.
      final saved = card;
      card = null;
      if (saved != null) _startCard(path, bytes, saved);
      if (!unchanged() || generation != _recoveryGeneration) {
        preserveLatest();
        return false;
      }
      final clearingGeneration = _recoveryGeneration + 1;
      try {
        final cleared = await _clearRecovery(
          stillCurrent: () =>
              unchanged() && clearingGeneration == _recoveryGeneration,
        );
        if (!cleared) {
          preserveLatest();
          return false;
        }
      } catch (error) {
        _error(
          error,
          message: tr(
            'Le projet est enregistré. L’ancienne copie de récupération n’a pas pu être retirée.',
          ),
        );
      }
      if (!unchanged() || clearingGeneration != _recoveryGeneration) {
        preserveLatest();
        return false;
      }
      setState(() {
        final shown = widget.files.shownPath(path);
        _status = () => trf('Projet enregistré : {0}', [shown]);
        _savedJustNow = true;
      });
      // A tick on the button for a moment: not every interface has the
      // line of the status, and the sounds may be off.
      _savedTimer?.cancel();
      _savedTimer = Timer(const Duration(milliseconds: 2500), () {
        if (mounted) setState(() => _savedJustNow = false);
      });
      _sound(StudioSound.saved);
      _react();
      if (mounted && softEffectsHere(context)) showConfetti(context);
      return true;
    } catch (error) {
      _error(
        error,
        message: tr('Enregistrement non terminé. Le dessin reste ouvert.'),
      );
      return false;
    } finally {
      card?.dispose();
      if (ticket != null) tracking.cancelSave(ticket);
      if (mounted && _busyLabel != previousLabel) {
        setState(() => _busyLabel = previousLabel);
      }
    }
  }

  static String get _reservedFolder => tr(
    'Ce dossier est celui où Color range ses propres copies. Choisis un autre endroit pour ton dessin.',
  );

  // Color's own folders hold its recovery copy and its album, which it
  // clears by itself: nothing there is the file of a drawing.
  bool _inOwnFolder(String path) =>
      (_storage?.owns(path) ?? false) || (_gallery?.owns(path) ?? false);

  void _startCard(String path, Uint8List project, _GalleryCard card) {
    late final Future<void> work;
    work = _rememberInGallery(
      path,
      project,
      card,
    ).whenComplete(() => _cardsInProgress.remove(work));
    _cardsInProgress.add(work);
  }

  /// Completes when the cards of the saves already made are written, or
  /// after [limit]: a card that is late is missing, nothing more.
  Future<void> _cardsSettled(Duration limit) async {
    if (_cardsInProgress.isEmpty) return;
    try {
      await Future.wait(_cardsInProgress.toList()).timeout(limit);
    } catch (_) {
      // Never an obstacle to what was waiting.
    }
  }

  Future<void> _rememberInGallery(
    String path,
    Uint8List project,
    _GalleryCard card,
  ) async {
    try {
      final gallery = _gallery;
      if (gallery == null) return;
      // After the frame that says the drawing is saved: the picture is the
      // album's business, not the save's.
      await Future<void>.delayed(Duration.zero);
      final thumbnail = await renderThumbnailOf(
        card.elements,
        width: card.width,
        height: card.height,
        paperRgb: card.paperRgb,
        background: card.background,
      );
      await gallery.remember(
        sourcePath: path,
        name: StudioFiles.fileName(path),
        project: project,
        thumbnailPng: thumbnail,
        width: card.width,
        height: card.height,
        elementCount: card.count,
        access: await widget.files.keepAccess(path),
      );
    } catch (_) {
      recordNativeDiagnostics('gallery-card-failed');
    } finally {
      card.dispose();
    }
  }

  /// The moment after the start when the folder of drawings is looked at.
  static const _adoptAfter = Duration(seconds: 2);
  Timer? _adoptTimer;
  Future<void>? _adopting;

  // The drawings whose picture could not be made in this session.
  final _unpictured = <String>{};

  /// Changes when cards came to the album by themselves.
  final _albumChanges = ValueNotifier<int>(0);

  /// Gives a card to each drawing of Color's own folder that has none
  /// (Color 1.4.1), on a tablet or a telephone: the album is the only way to
  /// them there. An earlier Color let their cards go beyond twenty-four, and
  /// an adult may put drawings in that folder. One at a time, and never
  /// while a finger draws.
  Future<void> _adoptDrawings() =>
      _adopting ??= _makeMissingCards().whenComplete(() => _adopting = null);

  Future<void> _makeMissingCards() async {
    final gallery = _gallery;
    if (gallery?.own == null) return;
    try {
      var made = 0;
      for (final found in await gallery!.uncarded()) {
        while (mounted && _drawing) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        if (!mounted) return;
        if (_unpictured.contains(found.path)) continue;
        if (await _makeCardOf(found, gallery)) {
          // A few at a time: the album is read again for each change.
          if (++made % 6 == 0 && mounted) _albumChanges.value++;
        } else {
          _unpictured.add(found.path);
        }
      }
      if (made % 6 != 0 && mounted) _albumChanges.value++;
    } catch (_) {
      recordNativeDiagnostics('gallery-adoption-failed');
    }
  }

  Future<bool> _makeCardOf(
    UncardedDrawing found,
    GalleryStorage gallery,
  ) async {
    PreparedProject? prepared;
    ui.Image? background;
    try {
      prepared = await widget.files.readPrepared(found.path);
      background = await _decodePreparedBackground(prepared);
      final document = prepared.document;
      final thumbnail = await renderThumbnail(
        document.visibleStrokes,
        width: document.width,
        height: document.height,
        paperRgb: document.paperRgb,
        background: background,
      );
      await gallery.remember(
        sourcePath: found.path,
        name: found.name,
        // No copy: the drawing itself is in Color's folder.
        project: Uint8List(0),
        thumbnailPng: thumbnail,
        width: document.width,
        height: document.height,
        elementCount: document.madeCount,
        savedAt: found.savedAt,
        ifAbsent: true,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      background?.dispose();
      prepared?.dispose();
    }
  }

  Future<void> _openGallery() async {
    final gallery = _gallery;
    _settleLatch();
    if (gallery == null || !_dialogAllowed) return;
    _finishStroke();
    // Drawings of Color's own folder that have no card yet come while the
    // album is looked at.
    unawaited(_adoptDrawings());
    var exportsAll = false;
    final entry = await _guardedDialog(
      () => showGalleryDialog(
        context,
        storage: gallery,
        // A drawing saved a moment ago has its card when the album opens.
        ready: _cardsSettled(const Duration(seconds: 3)),
        changes: _albumChanges,
        opensFiles: _options.opensFiles,
        screenKeyboard: _options.screenKeyboard,
        onExportAll: _options.exports ? () => exportsAll = true : null,
      ),
    );
    if (!mounted) return;
    if (exportsAll) return _exportAlbum(gallery);
    if (entry != null) await _openGalleryEntry(gallery, entry);
  }

  /// « Tout exporter » (Color 1.5): every drawing of the album in one ZIP
  /// file, each as an image, that anything opens, and as its project, that
  /// Color opens again. Nothing of the album nor of the files changes.
  Future<void> _exportAlbum(GalleryStorage gallery) async {
    if (_busy || _confirmationOpen || _document == null) return;
    setState(() => _busy = true);
    ZipFile? archive;
    String? draft;
    try {
      final entries = await gallery.list();
      if (entries.isEmpty || !mounted) return;
      final path = await widget.files.chooseArchive();
      if (path == null || !mounted) return;
      // Made apart: an archive of before, that this one was to replace, stays
      // when this one cannot be finished.
      draft = await widget.files.draftFor(path);
      archive = await ZipFile.create(draft);
      var left = 0;
      for (final (index, entry) in entries.indexed) {
        setState(
          () => _busyLabel = trf('Je rassemble tes dessins : {0} sur {1}…', [
            index + 1,
            entries.length,
          ]),
        );
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
        if (!await _addToArchive(archive, gallery, entry)) left++;
        if (!mounted) return;
      }
      if (archive.count == 0) {
        throw const FileSystemException('Aucun dessin lisible.');
      }
      await archive.close();
      await widget.files.deliver(draft, path, 'application/zip');
      if (!mounted) return;
      final shown = widget.files.shownPath(path);
      final done = entries.length - left;
      setState(
        () =>
            _status = () => trf('Dessins exportés : {0} · {1}', [done, shown]),
      );
      _sound(StudioSound.printed);
      _showProblem(
        StudioProblem.notice(
          left == 0
              ? tr(
                  'Tous tes dessins sont dans un seul fichier : une image et un projet Color pour chacun.',
                )
              : trf(
                  'Dessins exportés : {0}. Dessins que Color ne peut plus lire d’ici : {1}.',
                  [done, left],
                ),
        ),
      );
    } on CopyNotHandedOver {
      // The person closed the system's panel: nothing to say.
    } catch (error) {
      _error(error, message: tr('Tes dessins n’ont pas pu être exportés.'));
    } finally {
      await archive?.abandon();
      if (draft != null) await widget.files.dropDraft(draft);
      _releaseBusy();
    }
  }

  // One drawing: its file as it is, or the copy of the album; its image as
  // « Exporter » makes it. False when neither can be read.
  Future<bool> _addToArchive(
    ZipFile archive,
    GalleryStorage gallery,
    GalleryEntry entry,
  ) async {
    PreparedProject? prepared;
    ui.Image? background;
    Uint8List? project;
    Uint8List? image;
    try {
      try {
        project = await widget.files.read(await _fileOf(entry));
        prepared = await RustDocument.loadProjectBytes(project);
      } catch (_) {
        project = await gallery.readCopy(entry);
        if (project == null) return false;
        prepared = await RustDocument.loadProjectBytes(project);
      }
      background = await _decodePreparedBackground(prepared);
      final document = prepared.document;
      if (canExportDocumentPng(
        width: document.width,
        height: document.height,
        scale: 1,
      )) {
        image = await exportDocumentPng(
          document.visibleStrokes,
          width: document.width,
          height: document.height,
          scale: 1,
          background: background,
          paperRgb: document.paperRgb,
        );
      }
    } catch (_) {
      // This one only: the others go on.
      return false;
    } finally {
      background?.dispose();
      prepared?.dispose();
    }
    final title = entryTitle(entry);
    final moment = entry.savedAt.toLocal();
    if (image != null) {
      await archive.add(tr('Images'), title, '.png', image, moment: moment);
    }
    await archive.add(
      tr('Projets Color'),
      title,
      '.edupaint',
      project,
      moment: moment,
    );
    return true;
  }

  static String get _ownFolderStatus => tr(
    'Ce dessin vient d’un dossier que Color vide lui-même : il n’est pas encore rangé. Enregistrer te demandera où le mettre.',
  );

  // The copy of the album is the drawing as it was saved that day: say so,
  // in case a later save never reached the album.
  // On a tablet or a telephone, Enregistrer asks nothing: the drawing goes
  // back to its place.
  static String _galleryCopyStatus(GalleryEntry entry) {
    final moment = savedMoment(entry.savedAt.toLocal(), now: DateTime.now());
    return touchFirst
        ? trf('Dessin repris de la galerie, tel qu’il était {0}.', [moment])
        : trf(
            'Dessin repris de la galerie, tel qu’il était {0} · Enregistrer te demandera où le ranger.',
            [moment],
          );
  }

  static String get _replacedStatus => tr(
    'Ce dessin vient d’être remplacé sur le disque par celui que tu as enregistré : il n’existe plus qu’ici. Enregistre-le sous un autre nom pour le garder.',
  );

  // Beside the file that took its place, under a name that tells them apart.
  static String _earlierVersionPath(String path) {
    final name = StudioFiles.fileName(path);
    const extension = '.edupaint';
    final stem = name.toLowerCase().endsWith(extension)
        ? name.substring(0, name.length - extension.length)
        : name;
    return trf(
      '{0}'
      '{1} (version précédente){2}',
      [path.substring(0, path.length - name.length), stem, extension],
    );
  }

  /// Where the drawing of [entry] is: the path of its card, or, on a Mac,
  /// where macOS finds its file again, ready to be read and saved.
  Future<String> _fileOf(GalleryEntry entry) async {
    final access = entry.access;
    final found = access == null
        ? null
        : await widget.files.regainAccess(access);
    return found == null || _inOwnFolder(found) ? entry.sourcePath : found;
  }

  /// Reopens a card. The saved file itself when this program can still read
  /// it: Enregistrer then writes to it as usual. Otherwise the album's own
  /// copy, as a drawing without a file: nothing outside the album is touched
  /// until the user chooses a place again.
  Future<void> _openGalleryEntry(
    GalleryStorage gallery,
    GalleryEntry entry,
  ) async {
    if (_busy || _confirmationOpen || _document == null) return;
    setState(() => _busy = true);
    PreparedProject? candidate;
    ui.Image? candidateBackground;
    var rescued = false;
    try {
      setState(() => _busyLabel = tr('Ouverture de ton dessin…'));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final file = await _fileOf(entry);
      if (!mounted) return;
      String? path = file;
      try {
        candidate = await widget.files.readPrepared(file);
      } catch (error) {
        // Moved, renamed, or simply out of reach: a sandboxed program loses
        // the files chosen in an earlier session. A newer format is not a
        // matter of reach: say so rather than open an older copy silently.
        if (error is NewerProjectException) rethrow;
        path = null;
        final copy = await gallery.readCopy(entry);
        if (!mounted) return;
        if (copy == null) {
          // The file is there and damaged: what is intact may be saved.
          if (error is FormatException) {
            rescued = await _offerRescue(file);
            if (rescued) return;
            rethrow;
          }
          _showProblem(
            StudioProblem.notice(
              _options.opensFiles
                  ? tr(
                      'Ce dessin est trop grand pour être gardé dans la galerie, et son fichier n’est plus accessible d’ici. Retrouve-le avec Ouvrir.',
                    )
                  : tr(
                      'Ce dessin est trop grand pour être gardé dans la galerie, et son fichier n’est plus accessible d’ici. Un adulte peut le retrouver avec Ouvrir, dans une interface plus complète.',
                    ),
            ),
          );
          return;
        }
        candidate = await RustDocument.loadProjectBytes(copy);
      }
      if (!mounted) return;
      candidateBackground = await _decodePreparedBackground(candidate);
      if (!mounted) return;
      setState(() => _busyLabel = null);
      // Whether the drawing on the sheet is this card's own, opened from its
      // file or taken from its copy.
      final sameDrawing = (_currentPath ?? _saveSuggestion) == file;
      final beforeConfirmation = _successfulSaves;
      if (!await _confirmProceed() || !mounted) return;
      // What was read before the question is the drawing as it was then. A
      // save made in the question may have written this card's very file.
      var replaced = false;
      if (_successfulSaves != beforeConfirmation && _currentPath == file) {
        // This card's drawing, further along, was just saved to its file:
        // it is the drawing asked for, in its newest state. It stays.
        if (sameDrawing) return;
        // Another drawing took its place on the disk, and soon in the album.
        // What was read is the only copy left: it is kept as a drawing still
        // to be saved, never shown as if it were safe.
        replaced = true;
      }
      await _clearRecovery();
      if (!mounted) return;
      _replaceDocument(
        candidate.document,
        replaced ? null : path,
        background: candidateBackground,
        dirty: replaced,
        status: replaced
            ? () => _replacedStatus
            : path == null
            ? () => _galleryCopyStatus(entry)
            : null,
      );
      if (replaced) {
        _saveSuggestion = _earlierVersionPath(file);
        _scheduleRecovery();
        // Said where it stays in view: the line under the sheet soon speaks
        // of the recovery copy instead.
        _showProblem(StudioProblem.notice(_replacedStatus));
      } else if (path == null) {
        _saveSuggestion = file;
      } else if (path != entry.sourcePath) {
        // Moved or renamed by its owner: its card follows it.
        unawaited(
          gallery
              .follow(entry, path, StudioFiles.fileName(path))
              .catchError((Object _) {}),
        );
      }
      candidate.takeDocument();
      candidate = null;
      candidateBackground = null;
    } catch (error) {
      _error(
        error,
        message: error is NewerProjectException
            ? tr(
                'Ce dessin vient d’une version plus récente de Color. Installe la dernière version pour l’ouvrir. Le dessin actuel est conservé.',
              )
            : tr(
                'Ce dessin n’a pas pu être repris. Le dessin actuel est conservé.',
              ),
      );
    } finally {
      candidateBackground?.dispose();
      candidate?.dispose();
      if (!rescued) _releaseBusy();
    }
  }

  Future<void> _saveProject({bool saveAs = false}) async {
    if (_busy || _confirmationOpen || _document == null) return;
    _finishStroke();
    setState(() {
      _busy = true;
    });
    try {
      await _saveCurrent(saveAs: saveAs);
    } finally {
      _releaseBusy();
    }
  }

  Future<void> _chooseExport() async {
    if (_busy || _confirmationOpen || _document == null) return;
    if (!_options.exports) return;
    _finishStroke();
    final choice = await _guardedDialog(
      () => showExportDialog(
        context,
        width: _document!.width,
        height: _document!.height,
        hasBackground: _backgroundImage != null,
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case ExportChoice.svg:
        await _exportSvg();
      case ExportChoice.png:
        await _exportPng();
      case ExportChoice.largePng:
        await _exportPng(scale: 2);
    }
  }

  Future<void> _exportPng({int scale = 1}) async {
    if (_busy || _confirmationOpen || _document == null) return;
    if (!_options.exports) return;
    if (!canExportDocumentPng(
      width: _document!.width,
      height: _document!.height,
      scale: scale,
    )) {
      _showProblem(
        StudioProblem.notice(
          tr(
            'Cette feuille est trop grande pour une image PNG. Choisis le format SVG.',
          ),
        ),
      );
      return;
    }
    final diagnostic = beginNativeDiagnosticOperation('png-export');
    void observe(String phase, {String? outcome}) => diagnostic?.record(
      phase,
      busy: _busy,
      mounted: mounted,
      outcome: outcome,
    );
    observe('started');
    _finishStroke();
    setState(() {
      _busy = true;
    });
    observe('busy-entered');
    try {
      observe('choosePng-started');
      final path = await widget.files.choosePng(currentPath: _currentPath);
      observe(
        'choosePng-returned',
        outcome: path == null ? 'cancelled' : 'selected',
      );
      if (path == null || !mounted) return;
      final document = _document!;
      observe('renderer-started');
      final png = await exportDocumentPng(
        document.visibleStrokes,
        width: document.width,
        height: document.height,
        scale: scale,
        background: _backgroundImage,
        paperRgb: document.paperRgb,
        onPhase: diagnostic == null ? null : (phase) => observe(phase.name),
      );
      observe('renderer-returned');
      observe('writer-started');
      await widget.files.writePng(path, png);
      observe('writer-returned');
      if (mounted) {
        setState(() {
          final (width, height) = (
            document.width * scale,
            document.height * scale,
          );
          final shown = widget.files.shownPath(path);
          final unsaved = _dirty;
          _status = () => trf('Image PNG exportée ({0} × {1}) : {2}{3}', [
            width,
            height,
            shown,
            unsaved ? tr(' · projet encore à enregistrer') : '',
          ]);
        });
        observe('status-applied');
      }
    } on CopyNotHandedOver {
      // The person closed the system's panel: nothing to say.
      observe('cancelled');
    } catch (error) {
      observe('failed');
      _error(error, message: tr('L’image n’a pas pu être exportée.'));
    } finally {
      observe('finally-entered');
      _releaseBusy();
      observe('finally-completed');
    }
  }

  Future<void> _exportSvg() async {
    if (_busy || _confirmationOpen || _document == null) return;
    if (!_options.exports) return;
    _finishStroke();
    setState(() {
      _busy = true;
    });
    try {
      final path = await widget.files.chooseExport(currentPath: _currentPath);
      recordNativeDiagnostics('export-panel-returned');
      if (path == null || !mounted) return;
      final document = _document!;
      final revision = _documentRevision;
      final storage = _storage;
      final generation = _recoveryGeneration;
      bool unchanged() =>
          mounted &&
          identical(document, _document) &&
          identical(storage, _storage) &&
          revision == _documentRevision &&
          generation == _recoveryGeneration;
      if (svgExportUsesWorker(document)) {
        setState(() => _busyLabel = tr('Préparation de ton image SVG…'));
        await WidgetsBinding.instance.endOfFrame;
        if (!unchanged()) return;
      }
      final bytes = await prepareSvgBytes(document);
      if (!unchanged()) return;
      await widget.files.writeSvgBytes(path, bytes);
      recordNativeDiagnostics('svg-written');
      if (unchanged()) {
        setState(() {
          final shown = widget.files.shownPath(path);
          final unsaved = _dirty;
          _status = () => trf('Image SVG exportée : {0}{1}', [
            shown,
            unsaved ? tr(' · projet encore à enregistrer') : '',
          ]);
        });
      }
      // Export deliberately never marks the editable project as saved.
    } on CopyNotHandedOver {
      // The person closed the system's panel: nothing to say.
    } catch (error) {
      _error(error, message: tr('L’image n’a pas pu être exportée.'));
    } finally {
      _releaseBusy();
    }
  }

  static String get _noPrinter => tr(
    'Color ne trouve pas d’imprimante sur cet ordinateur. Demande à un adulte d’en installer une, puis recommence.',
  );
  static String get _printUnavailable => tr(
    'Cette version de Color ne sait pas imprimer sur cet ordinateur. Tu peux exporter ton dessin en image, puis imprimer l’image.',
  );
  // The same in an interface that does not offer « Exporter ».
  static String get _printUnavailableWithoutExport => tr(
    'Cette version de Color ne sait pas imprimer sur cet ordinateur. Demande à un adulte.',
  );

  // « Imprimer » hands the picture of the sheet to the print panel of the
  // system, where the person chooses the printer or gives up. Color itself
  // never sends anything to a printer, and printing changes nothing in the
  // project: it stays to be saved if it was.
  Future<void> _printDrawing() async {
    if (_busy || _confirmationOpen || _document == null) return;
    // Switched off in the options: neither its key nor its menu prints.
    if (!_options.printing) return;
    _finishStroke();
    setState(() {
      _busy = true;
      _busyLabel = tr('Préparation de ton dessin pour l’imprimante…');
    });
    try {
      // The label is on screen before the engine starts on the image.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final document = _document!;
      final image = await renderDocumentForPrint(
        document.visibleStrokes,
        width: document.width,
        height: document.height,
        background: _backgroundImage,
        paperRgb: document.paperRgb,
      );
      if (!mounted) return;
      // The drawing shows again behind the panel of the system.
      setState(() => _busyLabel = null);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final outcome = await widget.printer(
        rgba: image.rgba,
        width: image.width,
        height: image.height,
        jobName: StudioFiles.printJobName(_currentPath),
      );
      if (!mounted) return;
      switch (outcome) {
        case PrintOutcome.sent:
          setState(() {
            // Confirmed in the panel of the system, which may as well have
            // made a file of it: the studio only says what it knows.
            final unsaved = _dirty;
            _status = () => trf('Impression lancée{0}', [
              unsaved ? tr(' · projet encore à enregistrer') : '',
            ]);
          });
          _sound(StudioSound.printed);
        case PrintOutcome.cancelled:
          // Nothing happened: the status still says where the project stands.
          break;
        case PrintOutcome.noPrinter:
          _showProblem(StudioProblem.notice(_noPrinter));
        case PrintOutcome.unavailable:
          _showProblem(
            StudioProblem.notice(
              _options.exports
                  ? _printUnavailable
                  : _printUnavailableWithoutExport,
            ),
          );
      }
    } catch (error) {
      _error(error, message: tr('Le dessin n’a pas pu être imprimé.'));
    } finally {
      _releaseBusy();
    }
  }
}

/// What the album needs to draw the card of a save, captured with its bytes.
class _GalleryCard {
  _GalleryCard(
    this.elements, {
    required this.width,
    required this.height,
    required this.count,
    required this.paperRgb,
    required this.background,
  });
  final List<RenderedElement> elements;
  final int width;
  final int height;
  final int count;
  final int paperRgb;

  /// An owned handle of the image background, released by [dispose].
  ui.Image? background;

  void dispose() {
    background?.dispose();
    background = null;
  }
}

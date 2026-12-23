// SPDX-License-Identifier: MIT
import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'fit_to_screen.dart';
import 'french.dart';
import 'gallery_storage.dart';
import 'screen_keyboard.dart';
import 'slideshow.dart';
import 'studio_colors.dart';
import 'language.dart';
import 'studio_theme.dart';

/// « Mes dessins » : the cards of the album. Returns the card to reopen, or
/// null when the dialog is closed. Removing a card happens here; opening is
/// left to the studio, which owns the current drawing.
///
/// [ready] completes when the cards of the saves just made are written: the
/// album is read after it, so that a drawing saved a moment ago is there.
/// [changes] says that cards came by themselves: the album is read again.
/// [onExportAll] is told that « Tout exporter » was pressed, and the dialog
/// closes: the studio does it. Without it the button is not there.
Future<GalleryEntry?> showGalleryDialog(
  BuildContext context, {
  required GalleryStorage storage,
  DateTime Function() now = DateTime.now,
  Future<void>? ready,
  Listenable? changes,
  bool opensFiles = true,
  bool screenKeyboard = false,
  VoidCallback? onExportAll,
}) => showDialog<GalleryEntry>(
  context: context,
  builder: (_) => FitDialog(
    child: GalleryDialog(
      storage: storage,
      now: now,
      ready: ready,
      changes: changes,
      opensFiles: opensFiles,
      screenKeyboard: screenKeyboard,
      onExportAll: onExportAll,
    ),
  ),
);

/// Whether [bytes] begin as a PNG picture no larger than a thumbnail of the
/// album. A small file can announce a picture of hundreds of megabytes: what
/// the album did not write is not handed to the decoder on its word.
bool isThumbnailPng(Uint8List bytes, {int maxSide = 1024}) {
  const signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  const header = [0x49, 0x48, 0x44, 0x52]; // IHDR
  if (bytes.length < 33) return false;
  for (var index = 0; index < 8; index++) {
    if (bytes[index] != signature[index]) return false;
  }
  for (var index = 0; index < 4; index++) {
    if (bytes[12 + index] != header[index]) return false;
  }
  final data = ByteData.sublistView(bytes);
  final width = data.getUint32(16);
  final height = data.getUint32(20);
  return width >= 1 && width <= maxSide && height >= 1 && height <= maxSide;
}

/// The name written on a card: the file name without the extension of a
/// Color project, which says nothing to a child.
String cardTitle(String fileName) {
  const extension = '.edupaint';
  if (fileName.length <= extension.length ||
      !fileName.toLowerCase().endsWith(extension)) {
    return fileName;
  }
  final title = fileName.substring(0, fileName.length - extension.length);
  return title.trim().isEmpty ? fileName : title;
}

/// The name of a drawing in the album: the one that the child gave it, else
/// that of its file.
String entryTitle(GalleryEntry entry) => entry.given ?? cardTitle(entry.name);

class GalleryDialog extends StatefulWidget {
  const GalleryDialog({
    super.key,
    required this.storage,
    this.now = DateTime.now,
    this.ready,
    this.changes,
    this.opensFiles = true,
    this.screenKeyboard = false,
    this.onExportAll,
  });
  final GalleryStorage storage;
  final DateTime Function() now;
  final Future<void>? ready;
  final Listenable? changes;

  /// The interface offers « Ouvrir » : a sentence may send the child there.
  final bool opensFiles;

  /// A name is written with keys to click.
  final bool screenKeyboard;
  final VoidCallback? onExportAll;

  @override
  State<GalleryDialog> createState() => _GalleryDialogState();
}

class _GalleryDialogState extends State<GalleryDialog> {
  List<GalleryEntry>? _entries;

  // The drawings taken out of the album, on a tablet or a telephone; and
  // whether they are what is looked at.
  List<GalleryEntry> _removed = const [];
  bool _showsRemoved = false;
  bool _failed = false;

  /// Only the drawings with a heart.
  bool _lovedOnly = false;

  /// The cards shown at first, and added by « D'autres dessins » : an album
  /// of hundreds never decodes all its pictures at once.
  static const _step = 24;
  int _shown = _step;
  // The picture of each card, read once; null for one that is not a
  // thumbnail of the album.
  final _thumbnails = <String, Future<MemoryImage?>>{};
  final _decoded = <MemoryImage>[];

  @override
  void initState() {
    super.initState();
    widget.changes?.addListener(_changed);
    _load(after: widget.ready);
  }

  void _changed() {
    // The first reading is still to come, and will see them.
    if (_entries != null) _load();
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_changed);
    // The pictures of this opening do not stay in the cache of images.
    for (final image in _decoded) {
      image.evict();
    }
    super.dispose();
  }

  Future<MemoryImage?> _thumbnail(GalleryEntry entry) async {
    final bytes = await widget.storage.readThumbnail(entry);
    if (!isThumbnailPng(bytes)) return null;
    final image = MemoryImage(bytes);
    if (mounted) {
      _decoded.add(image);
    }
    return image;
  }

  Future<void> _load({Future<void>? after}) async {
    try {
      try {
        await after;
      } catch (_) {
        // A card that could not be made is simply not there.
      }
      final entries = await widget.storage.list();
      final removed = widget.storage.own == null
          ? const <GalleryEntry>[]
          : await widget.storage.listRemoved();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _removed = removed;
        if (removed.isEmpty) _showsRemoved = false;
        if (!entries.any((entry) => entry.loved)) _lovedOnly = false;
        _failed = false;
      });
    } catch (_) {
      // The album is a convenience: say that it cannot be shown, no more.
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _remove(GalleryEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => FitDialog(
        child: AlertDialog(
          key: const Key('galleryForgetDialog'),
          title: Text(
            trf('Retirer « {0} » de la galerie ?', [entryTitle(entry)]),
          ),
          content: Text(
            widget.storage.own == null
                ? tr(
                    'Sa carte disparaît d’ici, avec la copie que la galerie en gardait. Ton fichier enregistré reste à sa place.',
                  )
                : tr(
                    'Il quitte la galerie sans être effacé : tu le retrouveras dans « Dessins retirés ».',
                  ),
          ),
          actions: [
            TextButton(
              key: const Key('cancelGalleryForget'),
              style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Annuler')),
            ),
            FilledButton(
              key: const Key('confirmGalleryForget'),
              style: FilledButton.styleFrom(minimumSize: const Size(88, 48)),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                widget.storage.own == null
                    ? tr('Retirer la carte')
                    : tr('Retirer le dessin'),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.storage.forget(entry);
    } catch (_) {
      // The list below shows what is really left.
    }
    unawaited(_thumbnails.remove(entry.id));
    await _load();
  }

  Future<void> _restore(GalleryEntry entry) async {
    try {
      await widget.storage.restore(entry);
    } catch (_) {
      // The list below shows where it really is.
    }
    await _load();
  }

  Future<void> _love(GalleryEntry entry) async {
    try {
      await widget.storage.love(entry, !entry.loved);
    } catch (_) {
      // The list below shows whether the heart is there.
    }
    await _load();
  }

  Future<void> _rename(GalleryEntry entry) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => FitDialog(
        child: _RenameDialog(
          entry: entry,
          screenKeyboard: widget.screenKeyboard,
        ),
      ),
    );
    if (name == null || !mounted) return;
    try {
      // Its own name, or none: that of its file.
      await widget.storage.rename(
        entry,
        name.trim() == cardTitle(entry.name) ? '' : name,
      );
    } catch (_) {
      // The list below shows the name it has.
    }
    await _load();
  }

  /// A few drawings are found at a glance; from this many on, they are under
  /// the title of their month.
  static const _manyDrawings = 9;

  List<Widget> _byMonth(List<GalleryEntry> cards) {
    final many = cards.length >= _manyDrawings;
    final months = <String, List<GalleryEntry>>{};
    for (final entry in cards) {
      months
          .putIfAbsent(many ? monthName(entry.savedAt.toLocal()) : '', () => [])
          .add(entry);
    }
    return [
      for (final MapEntry(key: month, value: drawn) in months.entries) ...[
        if (months.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
            child: Semantics(
              header: true,
              child: Text(
                month,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [for (final entry in drawn) _card(entry)],
        ),
      ],
    ];
  }

  Widget _action({
    required String name,
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    Color? color,
    bool? chosen,
  }) => Tooltip(
    message: label,
    excludeFromSemantics: true,
    child: IconButton(
      key: Key(name),
      isSelected: chosen,
      constraints: const BoxConstraints.tightFor(width: 56, height: 48),
      onPressed: onPressed,
      icon: Icon(
        icon,
        size: 22,
        color: color ?? studioInk,
        semanticLabel: label,
      ),
    ),
  );

  static const _nameStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
  );

  Widget _card(GalleryEntry entry) {
    final out = entry.removed;
    final title = entryTitle(entry);
    final saved = savedMoment(entry.savedAt.toLocal(), now: widget.now());
    final thumbnail = _thumbnails.putIfAbsent(
      entry.id,
      () => _thumbnail(entry),
    );
    return SizedBox(
      width: 196,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            key: Key('gallery-open-${entry.id}'),
            // A removed drawing first goes back to the album.
            onPressed: out
                ? () => _restore(entry)
                : () => Navigator.pop(context, entry),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.all(8),
              backgroundColor: studioTile().color,
              foregroundColor: studioInk,
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                borderRadius: studioPanelCorners(18),
              ),
            ),
            // One name for the whole card; the picture only illustrates it.
            child: Semantics(
              label: out
                  ? trf('Remettre {0} dans la galerie', [title])
                  : trf('Reprendre {0}, enregistré {1}', [title, saved]),
              excludeSemantics: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AspectRatio(
                    aspectRatio: 3 / 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: studioSheetBackdrop,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: FutureBuilder<MemoryImage?>(
                          future: thumbnail,
                          builder: (context, snapshot) {
                            final image = snapshot.data;
                            if (image == null) {
                              return snapshot.connectionState ==
                                      ConnectionState.done
                                  ? const Icon(Icons.image_not_supported)
                                  : const SizedBox.shrink();
                            }
                            return Image(
                              image: image,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.image_not_supported),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Two lines are kept for every name, at any size of text:
                  // the cards of a row end together.
                  Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      const Text('\n', style: _nameStyle),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: _nameStyle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    saved,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          Center(
            child: out
                ? TextButton.icon(
                    key: Key('gallery-restore-${entry.id}'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => _restore(entry),
                    icon: const Icon(Icons.undo, size: 18),
                    label: Text(
                      tr('Remettre'),
                      semanticsLabel: trf('Remettre {0} dans la galerie', [
                        title,
                      ]),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _action(
                        name: 'gallery-love-${entry.id}',
                        label: entry.loved
                            ? trf('Enlever le cœur de {0}', [title])
                            : trf('Mettre un cœur à {0}', [title]),
                        icon: entry.loved
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: entry.loved ? const Color(0xffd13a4b) : null,
                        chosen: entry.loved,
                        onPressed: () => _love(entry),
                      ),
                      _action(
                        name: 'gallery-rename-${entry.id}',
                        label: trf('Donner un nom à {0}', [title]),
                        icon: Icons.edit_outlined,
                        onPressed: () => _rename(entry),
                      ),
                      _action(
                        name: 'gallery-forget-${entry.id}',
                        label: trf('Retirer {0} de la galerie', [title]),
                        icon: Icons.close,
                        onPressed: () => _remove(entry),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    final all = _showsRemoved ? _removed : entries ?? const <GalleryEntry>[];
    final loved = !_showsRemoved && all.any((entry) => entry.loved);
    final cards = loved && _lovedOnly
        ? [
            for (final entry in all)
              if (entry.loved) entry,
          ]
        : all;
    return AlertDialog(
      key: const Key('galleryDialog'),
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(_showsRemoved ? tr('Dessins retirés') : tr('Mes dessins')),
      content: SizedBox(
        width: 640,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_failed)
              Text(
                widget.opensFiles
                    ? tr(
                        'La galerie ne peut pas être affichée pour le moment. Tes fichiers enregistrés ne sont pas concernés : retrouve-les avec Ouvrir.',
                      )
                    : tr(
                        'La galerie ne peut pas être affichée pour le moment. Tes fichiers enregistrés ne sont pas concernés.',
                      ),
                key: const Key('galleryUnavailable'),
              )
            else if (entries == null)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (cards.isEmpty)
              Text(
                tr(
                  'Aucun dessin pour le moment. Dès que tu enregistres un dessin, il se range ici.',
                ),
                key: Key('galleryEmpty'),
              )
            else ...[
              Text(
                _showsRemoved
                    ? tr(
                        'Ces dessins ne sont plus dans la galerie. Remets-y ceux que tu veux reprendre.',
                      )
                    : tr(
                        'Tes dessins enregistrés sont rangés ici. Choisis-en un pour le reprendre.',
                      ),
              ),
              if (loved) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final only in const [false, true])
                      ChoiceChip(
                        key: Key(only ? 'galleryLoved' : 'galleryAll'),
                        avatar: only
                            ? const Icon(
                                Icons.favorite,
                                size: 18,
                                color: Color(0xffd13a4b),
                              )
                            : null,
                        showCheckmark: false,
                        label: Text(only ? tr('Mes préférés') : tr('Tous')),
                        labelStyle: const TextStyle(fontSize: 15),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        selected: _lovedOnly == only,
                        onSelected: (_) => setState(() {
                          _lovedOnly = only;
                          _shown = _step;
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              ..._byMonth(cards.take(_shown).toList()),
              if (cards.length > _shown)
                Center(
                  child: TextButton.icon(
                    key: const Key('galleryMore'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(88, 48),
                    ),
                    onPressed: () => setState(() => _shown += _step),
                    icon: const Icon(Icons.expand_more),
                    label: Text(tr('Voir d’autres dessins')),
                  ),
                ),
            ],
            if (!_failed && _removed.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const Key('galleryRemoved'),
                  style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
                  onPressed: () => setState(() {
                    _showsRemoved = !_showsRemoved;
                    _shown = _step;
                  }),
                  icon: Icon(
                    _showsRemoved ? Icons.arrow_back : Icons.inventory_2,
                    size: 20,
                  ),
                  label: Text(
                    _showsRemoved ? tr('Mes dessins') : tr('Dessins retirés'),
                  ),
                ),
              ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(16),
      actions: [
        // The drawings one after the other, the whole screen for each.
        if (entries != null && entries.isNotEmpty && !_showsRemoved)
          TextButton.icon(
            key: const Key('gallerySlideshow'),
            style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
            onPressed: () => showSlideshow(
              context,
              storage: widget.storage,
              entries: loved && _lovedOnly ? cards : entries,
            ),
            icon: const Icon(Icons.slideshow),
            label: Text(tr('Diaporama')),
          ),
        if (widget.onExportAll != null &&
            entries != null &&
            entries.isNotEmpty &&
            !_showsRemoved)
          TextButton.icon(
            key: const Key('galleryExportAll'),
            style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
            onPressed: () {
              widget.onExportAll!();
              Navigator.pop(context);
            },
            icon: const Icon(Icons.inventory_2_outlined),
            label: Text(tr('Tout exporter')),
          ),
        FilledButton(
          key: const Key('closeGallery'),
          // Entrée returns to the drawing: it never replaces it by accident.
          autofocus: true,
          style: FilledButton.styleFrom(minimumSize: const Size(88, 48)),
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Revenir au dessin')),
        ),
      ],
    );
  }
}

/// The name of a drawing in the album. Nothing written gives back that of
/// its file.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.entry, required this.screenKeyboard});
  final GalleryEntry entry;
  final bool screenKeyboard;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: entryTitle(widget.entry))
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: entryTitle(widget.entry).length,
    );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _keep() => Navigator.pop(context, _name.text);

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('galleryRenameDialog'),
    scrollable: true,
    title: Text(tr('Quel est son nom ?')),
    content: SizedBox(
      width: widget.screenKeyboard ? ScreenKeyboard.width : 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('galleryName'),
            controller: _name,
            autofocus: true,
            maxLength: GalleryStorage.longestName,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 18),
            onSubmitted: (_) => _keep(),
          ),
          if (widget.screenKeyboard) ...[
            const SizedBox(height: 8),
            ScreenKeyboard(
              controller: _name,
              limit: GalleryStorage.longestName,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            tr(
              'C’est le nom qu’il a dans « Mes dessins ». Son fichier garde le sien.',
            ),
            style: const TextStyle(fontSize: 13, height: 1.3),
          ),
        ],
      ),
    ),
    actionsPadding: const EdgeInsets.all(16),
    actions: [
      TextButton(
        key: const Key('cancelGalleryName'),
        style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
        onPressed: () => Navigator.pop(context),
        child: Text(tr('Annuler')),
      ),
      FilledButton(
        key: const Key('keepGalleryName'),
        style: FilledButton.styleFrom(minimumSize: const Size(88, 48)),
        onPressed: _keep,
        child: Text(tr('Valider')),
      ),
    ],
  );
}

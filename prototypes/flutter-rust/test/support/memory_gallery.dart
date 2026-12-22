// SPDX-License-Identifier: MIT
import 'dart:io';
import 'dart:typed_data';

import 'package:edupaint_flutter_study/gallery_storage.dart';

/// The album without a folder, for tests of the interface. It keeps the same
/// cards under the same names as the real album; the folder, its bounds and
/// its cleaning are exercised on a real disk by gallery_storage_test.dart.
class MemoryGallery extends GalleryStorage {
  MemoryGallery({super.maxCopyBytes, super.ownDrawings})
    : super(directory: Directory('unused-in-memory-gallery'));

  final _entries = <String, GalleryEntry>{};
  final _thumbnails = <String, Uint8List>{};
  final _copies = <String, Uint8List>{};

  /// Simulated failures of the album's folder.
  bool failRemember = false;
  bool failList = false;
  bool failCopy = false;

  /// While set, [remember] does not answer, as on a folder that hangs.
  Future<void>? holdRemember;

  /// Completed calls of [remember], successful or not.
  int rememberCalls = 0;

  /// Cards, most recently saved first, as [list] returns them.
  List<GalleryEntry> get entries => _sorted(removed: false);

  List<GalleryEntry> _sorted({required bool removed}) {
    final sorted =
        [
          for (final entry in _entries.values)
            if (entry.removed == removed) entry,
        ]..sort((a, b) {
          final byDate = b.savedAt.compareTo(a.savedAt);
          return byDate != 0 ? byDate : a.id.compareTo(b.id);
        });
    return List.unmodifiable(sorted);
  }

  Uint8List? thumbnailOf(GalleryEntry entry) => _thumbnails[entry.id];
  Uint8List? copyOf(GalleryEntry entry) => _copies[entry.id];

  @override
  Future<List<GalleryEntry>> list() async {
    if (failList) throw const FileSystemException('Simulated unreadable album');
    return entries;
  }

  @override
  Future<void> remember({
    required String sourcePath,
    required String name,
    required Uint8List project,
    required Uint8List thumbnailPng,
    required int width,
    required int height,
    required int elementCount,
    DateTime? savedAt,
    bool ifAbsent = false,
    Uint8List? access,
  }) async {
    // Like the real album: nothing of its own folder gets a card.
    if (owns(sourcePath)) throw ArgumentError('Carte de galerie invalide.');
    await holdRemember;
    rememberCalls++;
    if (failRemember) throw const FileSystemException('Simulated full disk');
    final id = GalleryStorage.idFor(sourcePath);
    final keepsCopy = project.isNotEmpty && project.length <= maxCopyBytes;
    final before = _entries[id];
    _entries[id] = GalleryEntry(
      id: id,
      name: name,
      sourcePath: sourcePath,
      savedAt: (savedAt ?? DateTime.now()).toUtc(),
      width: width,
      height: height,
      elementCount: elementCount,
      copyBytes: keepsCopy ? project.length : 0,
      thumbnailBytes: thumbnailPng.length,
      loved: before?.loved ?? false,
      given: before?.given,
      access: access,
    );
    _thumbnails[id] = Uint8List.fromList(thumbnailPng);
    if (keepsCopy) {
      _copies[id] = Uint8List.fromList(project);
    } else {
      _copies.remove(id);
    }
  }

  @override
  Future<Uint8List> readThumbnail(GalleryEntry entry) async {
    final bytes = _thumbnails[entry.id];
    if (bytes == null) throw const FileSystemException('Simulated missing');
    return Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List?> readCopy(GalleryEntry entry) async {
    if (failCopy) throw const FileSystemException('Simulated unreadable copy');
    final bytes = _copies[entry.id];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  Future<List<GalleryEntry>> listRemoved() async => _sorted(removed: true);

  @override
  Future<List<UncardedDrawing>> uncarded() async => const [];

  @override
  Future<void> restore(GalleryEntry entry) async => _mark(entry, false);

  void _mark(GalleryEntry entry, bool removed) => _entries[entry.id] =
      _entries[entry.id]!.copyWith(copyBytes: 0, removed: removed);

  @override
  Future<void> love(GalleryEntry entry, bool loved) async =>
      _entries[entry.id] = _entries[entry.id]!.copyWith(loved: loved);

  @override
  Future<void> rename(GalleryEntry entry, String name) async =>
      _entries[entry.id] = _entries[entry.id]!.copyWith(
        given: () => name.trim().isEmpty ? null : name.trim(),
      );

  @override
  Future<void> follow(GalleryEntry entry, String path, String name) async {
    final id = GalleryStorage.idFor(path);
    final was = _entries.remove(entry.id);
    final thumbnail = _thumbnails.remove(entry.id);
    final copy = _copies.remove(entry.id);
    if (was == null || _entries.containsKey(id)) return;
    _entries[id] = GalleryEntry(
      id: id,
      name: name,
      sourcePath: path,
      savedAt: was.savedAt,
      width: was.width,
      height: was.height,
      elementCount: was.elementCount,
      copyBytes: was.copyBytes,
      thumbnailBytes: was.thumbnailBytes,
      loved: was.loved,
      given: was.given,
      access: was.access,
    );
    _thumbnails[id] = thumbnail!;
    if (copy != null) _copies[id] = copy;
  }

  @override
  Future<void> forget(GalleryEntry entry) async {
    // As the real album does with a drawing of Color's own folder.
    if (own?.nameOf(entry.sourcePath) != null) return _mark(entry, true);
    _entries.remove(entry.id);
    _thumbnails.remove(entry.id);
    _copies.remove(entry.id);
  }
}

// SPDX-License-Identifier: MIT
// « Emporter le film » (Color 1.5): the film of a drawing in a file, for the
// grandparents. A video on a Mac, an iPhone or an iPad, made by the system
// itself; elsewhere an animated GIF, made by the core, that every telephone,
// browser and message plays.
import 'dart:io';

import 'package:flutter/services.dart';

import 'replay_dialog.dart';
import 'rust_document.dart';

/// What a film becomes.
enum FilmKind {
  gif('.gif', 'image/gif', longest: 720, picture: Duration(milliseconds: 80)),
  video(
    '.mp4',
    'video/mp4',
    longest: 1200,
    picture: Duration(milliseconds: 40),
  );

  const FilmKind(
    this.extension,
    this.mime, {
    required this.longest,
    required this.picture,
  });
  final String extension;
  final String mime;

  /// The longest side of its pictures, in pixels.
  final int longest;

  /// How long each picture stays.
  final Duration picture;

  /// What this device makes.
  static FilmKind get ofDevice =>
      Platform.isMacOS || Platform.isIOS ? video : gif;
}

/// Receives the pictures of a film, in their order.
abstract interface class FilmMaker {
  /// Pictures shown before the first one, for their colours only.
  Future<void> learn(Uint8List rgba);
  Future<void> add(Uint8List rgba, Duration stays);

  /// Ends the film and writes its file.
  Future<void> finish();

  /// Lets go of everything; after [finish] too.
  Future<void> dispose();
}

class GifMaker implements FilmMaker {
  GifMaker(this.path, int width, int height)
    : _film = RustDocument.newFilm(width, height);
  final String path;
  final GifFilm _film;

  @override
  Future<void> learn(Uint8List rgba) async => _film.learn(rgba);
  @override
  Future<void> add(Uint8List rgba, Duration stays) async =>
      _film.add(rgba, stays);
  @override
  Future<void> finish() => File(path).writeAsBytes(_film.finish(), flush: true);
  @override
  Future<void> dispose() async => _film.dispose();
}

/// The video of the system: MainFlutterWindow.swift, AppDelegate.swift.
class VideoMaker implements FilmMaker {
  VideoMaker._(this._channel);

  static Future<VideoMaker> begin(
    String path,
    int width,
    int height, {
    MethodChannel channel = const MethodChannel('org.edupaint/film'),
  }) async {
    final ready = await channel.invokeMethod<bool>('begin', {
      'path': path,
      'width': width,
      'height': height,
    });
    if (ready != true) throw StateError('La vidéo ne peut pas être préparée.');
    return VideoMaker._(channel);
  }

  final MethodChannel _channel;
  bool _over = false;

  @override
  Future<void> learn(Uint8List rgba) async {}

  @override
  Future<void> add(Uint8List rgba, Duration stays) async {
    final taken = await _channel.invokeMethod<bool>('add', {
      'rgba': rgba,
      'milliseconds': stays.inMilliseconds,
    });
    if (taken != true) throw StateError('La vidéo s’est arrêtée.');
  }

  @override
  Future<void> finish() async {
    final done = await _channel.invokeMethod<bool>('finish');
    _over = true;
    if (done != true) throw StateError('La vidéo n’a pas pu être terminée.');
  }

  @override
  Future<void> dispose() async {
    if (_over) return;
    _over = true;
    try {
      await _channel.invokeMethod<void>('abandon');
    } catch (_) {
      // Nothing was begun.
    }
  }
}

/// The sheet as it was before the first trait stays this long, so that one
/// sees where the film begins.
const filmBefore = Duration(milliseconds: 400);

/// The finished drawing stays this long before the film begins again.
const filmAfter = Duration(milliseconds: 2500);

/// Hands the pictures of [film] to [maker]: its colours first, then all of
/// them, the last one for longer. [onProgress] goes from 0 to 1; false stops
/// there, and nothing is finished.
Future<bool> makeFilm(
  FilmPictures film,
  FilmMaker maker, {
  required FilmKind kind,
  required bool Function(double progress) onProgress,
}) async {
  if (kind == FilmKind.gif) {
    // What the last picture hides has its colours in the film too.
    const looks = 8;
    for (var look = looks; look > 0; look--) {
      await maker.learn(await film.at(film.total * (look / looks)));
      if (!onProgress(.1 * (looks - look + 1) / looks)) return false;
    }
  }
  final count = (film.total.inMicroseconds / kind.picture.inMicroseconds)
      .ceil();
  await maker.add(await film.at(Duration.zero), filmBefore);
  for (var index = 1; index <= count; index++) {
    final last = index == count;
    await maker.add(
      await film.at(last ? film.total : kind.picture * index),
      last ? filmAfter : kind.picture,
    );
    if (!onProgress(.1 + .9 * index / count)) return false;
  }
  await maker.finish();
  return true;
}

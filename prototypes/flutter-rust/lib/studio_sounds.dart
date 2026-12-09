// SPDX-License-Identifier: MIT
// The small sounds of the studio: recordings compiled into the Rust core,
// which also plays them where it has a player of its own (Windows, Linux,
// Android); elsewhere the runner of the system plays the WAV bytes it is
// handed (macOS, iOS, in Swift). A sound is never worth an error: whatever
// fails here is silence. How a tool sounds while it travels over the sheet
// is gesture_sounds.dart.
import 'package:flutter/services.dart';

import 'rust_document.dart';

/// The sounds of the core, by their identifiers: positions in its catalogue,
/// which only ever grows. Each one says how long it lasts, in milliseconds:
/// the gestures play their grains one after the other by it.
enum StudioSound {
  tool(0, 'outil', 250),
  colour(1, 'couleur', 250),
  stroke(2, 'trait', 280),
  shape(3, 'forme', 280),
  stamp(4, 'tampon', 450),
  fill(5, 'pot', 900),
  erase(6, 'gomme', 280),
  undo(7, 'annuler', 440),
  redo(8, 'retablir', 700),
  sheet(9, 'feuille', 780),
  saved(10, 'enregistre', 1000),
  notice(11, 'oups', 900),
  film(12, 'film', 1000),
  bravo(13, 'bravo', 1000),
  click(14, 'clic', 23),
  text(15, 'texte', 200),
  select(16, 'choisir', 51),
  printed(17, 'imprime', 1000),
  // Color 1.3: the grains of the tools that travel over the sheet, the two
  // light ones first; the steps of the bricks and of the confetti; the
  // space bar and the bell of the typewriter.
  brush1(18, 'pinceau1', 280),
  brush2(19, 'pinceau2', 280),
  brush3(20, 'pinceau3', 280),
  brush4(21, 'pinceau4', 280),
  felt(22, 'feutre', 280),
  felt1(23, 'feutre1', 280),
  felt2(24, 'feutre2', 280),
  felt3(25, 'feutre3', 280),
  felt4(26, 'feutre4', 280),
  nib(27, 'plume', 280),
  nib1(28, 'plume1', 280),
  nib2(29, 'plume2', 280),
  nib3(30, 'plume3', 280),
  nib4(31, 'plume4', 280),
  chalk(32, 'craie', 280),
  chalk1(33, 'craie1', 280),
  chalk2(34, 'craie2', 280),
  chalk3(35, 'craie3', 280),
  chalk4(36, 'craie4', 280),
  airbrush(37, 'aerographe', 280),
  airbrush1(38, 'aerographe1', 280),
  airbrush2(39, 'aerographe2', 280),
  airbrush3(40, 'aerographe3', 280),
  airbrush4(41, 'aerographe4', 280),
  pencil1(42, 'crayon1', 280),
  pencil2(43, 'crayon2', 280),
  pencil3(44, 'crayon3', 280),
  pencil4(45, 'crayon4', 280),
  eraser1(46, 'gomme1', 280),
  eraser2(47, 'gomme2', 280),
  eraser3(48, 'gomme3', 280),
  eraser4(49, 'gomme4', 280),
  rainbow(50, 'arcenciel', 300),
  rainbow1(51, 'arcenciel1', 300),
  rainbow2(52, 'arcenciel2', 300),
  rainbow3(53, 'arcenciel3', 300),
  rainbow4(54, 'arcenciel4', 300),
  grass(55, 'herbe', 280),
  grass1(56, 'herbe1', 280),
  grass2(57, 'herbe2', 280),
  grass3(58, 'herbe3', 280),
  grass4(59, 'herbe4', 280),
  bricks(60, 'briques', 260),
  bricks1(61, 'briques1', 260),
  bricks2(62, 'briques2', 35),
  bricks3(63, 'briques3', 232),
  confetti(64, 'confettis', 128),
  confetti1(65, 'confettis1', 99),
  confetti2(66, 'confettis2', 100),
  confetti3(67, 'confettis3', 125),
  confetti4(68, 'confettis4', 145),
  space(69, 'espace', 360),
  bell(70, 'sonnette', 1000);

  const StudioSound(this.id, this.key, this.milliseconds);
  final int id;

  /// The name the core gives it: a test compares the two lists.
  final String key;

  /// How long it lasts, its last sample included; a test compares it with
  /// the WAV file of the core.
  final int milliseconds;

  Duration get length => Duration(milliseconds: milliseconds);
}

/// What plays the sounds of the studio.
abstract interface class SoundPlayer {
  /// Starts [sound] and returns at once; never throws.
  void play(StudioSound sound);
}

/// The player of a studio that makes no sound: tests, and whoever builds a
/// studio without saying otherwise.
class SilentSounds implements SoundPlayer {
  const SilentSounds();
  @override
  void play(StudioSound sound) {}
}

/// The player of the running application.
class SystemSounds implements SoundPlayer {
  SystemSounds({MethodChannel? channel, int Function(int id)? core})
    : _channel = channel ?? const MethodChannel('org.edupaint/sound'),
      _core = core ?? RustDocument.playSound;

  final MethodChannel _channel;
  final int Function(int id) _core;

  // The core said it has no player on this system: the runner is asked.
  bool _throughRunner = false;
  // Nothing plays sounds here: every later request is dropped at once.
  bool _mute = false;
  // The sounds whose bytes the runner already holds.
  final _handed = <int>{};
  StudioSound? _last;
  final _sinceLast = Stopwatch();

  /// The same sound asked again within this time is one sound: a glide of
  /// the eraser over ten elements is not ten noises on top of each other.
  static const sameSoundGap = Duration(milliseconds: 45);

  @override
  void play(StudioSound sound) {
    if (_mute) return;
    if (_last == sound &&
        _sinceLast.isRunning &&
        _sinceLast.elapsed < sameSoundGap) {
      return;
    }
    _last = sound;
    _sinceLast
      ..reset()
      ..start();
    try {
      if (!_throughRunner) {
        final answer = _core(sound.id);
        if (answer != 1) return;
        _throughRunner = true;
      }
      _askRunner(sound);
    } catch (_) {
      _mute = true;
    }
  }

  Future<void> _askRunner(StudioSound sound) async {
    try {
      // The bytes travel once; afterwards the identifier is enough.
      final known = _handed.contains(sound.id);
      final played = await _channel.invokeMethod<bool>('play', {
        'id': sound.id,
        if (!known) 'wav': RustDocument.soundWav(sound.id),
      });
      if (played == true) {
        _handed.add(sound.id);
      } else if (known) {
        // The runner no longer holds it: the next request hands it again.
        _handed.remove(sound.id);
      }
    } on MissingPluginException {
      // This runner plays no sound, and the core does not either.
      _mute = true;
    } catch (_) {
      // One sound lost.
    }
  }
}

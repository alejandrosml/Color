// SPDX-License-Identifier: MIT
// How a tool sounds while it travels over the sheet (Color 1.3): its contact
// when it touches the sheet, then grains of about a quarter of a second, one
// after the other while the hand moves — never when it stays still —, the
// light ones when it goes slowly, the pressed ones when it goes fast or a
// stylus presses hard. The airbrush breathes as long as it is pressed; the
// bricks and the confetti of the magic are heard one by one along the way.
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'object_look.dart' show BrushTool;
import 'studio_sounds.dart';

/// The sounds of a tool that travels over the sheet: what is heard when it
/// touches the sheet, and what follows while it moves.
enum SoundVoice {
  /// The round brush, and the mirror of the magic.
  brush(StudioSound.stroke, [
    StudioSound.brush1,
    StudioSound.brush2,
    StudioSound.brush3,
    StudioSound.brush4,
  ]),
  felt(StudioSound.felt, [
    StudioSound.felt1,
    StudioSound.felt2,
    StudioSound.felt3,
    StudioSound.felt4,
  ]),

  /// « Plume ».
  nib(StudioSound.nib, [
    StudioSound.nib1,
    StudioSound.nib2,
    StudioSound.nib3,
    StudioSound.nib4,
  ]),

  /// Each grain of the chalk is one stroke: a tap, then a scratch.
  chalk(StudioSound.chalk, [
    StudioSound.chalk1,
    StudioSound.chalk2,
    StudioSound.chalk3,
    StudioSound.chalk4,
  ]),

  /// A spray breathes as long as it is pressed, whether the hand moves or
  /// not, always at the same strength.
  airbrush(StudioSound.airbrush, [
    StudioSound.airbrush1,
    StudioSound.airbrush2,
    StudioSound.airbrush3,
    StudioSound.airbrush4,
  ], held: true),

  /// The pencil of the lines, rectangles, ovals, shapes, and of the magnet.
  pencil(StudioSound.shape, [
    StudioSound.pencil1,
    StudioSound.pencil2,
    StudioSound.pencil3,
    StudioSound.pencil4,
  ]),
  eraser(StudioSound.erase, [
    StudioSound.eraser1,
    StudioSound.eraser2,
    StudioSound.eraser3,
    StudioSound.eraser4,
  ]),
  rainbow(StudioSound.rainbow, [
    StudioSound.rainbow1,
    StudioSound.rainbow2,
    StudioSound.rainbow3,
    StudioSound.rainbow4,
  ]),
  grass(StudioSound.grass, [
    StudioSound.grass1,
    StudioSound.grass2,
    StudioSound.grass3,
    StudioSound.grass4,
  ]),

  /// A brick laid, then another, as the wall rises.
  bricks(StudioSound.bricks, [
    StudioSound.bricks1,
    StudioSound.bricks2,
    StudioSound.bricks3,
  ], steps: true),

  /// A bubble bursts, then another, as the confetti fly.
  confetti(StudioSound.confetti, [
    StudioSound.confetti1,
    StudioSound.confetti2,
    StudioSound.confetti3,
    StudioSound.confetti4,
  ], steps: true);

  const SoundVoice(
    this.contact,
    this.grains, {
    this.held = false,
    this.steps = false,
  });

  /// Heard when the tool touches the sheet.
  final StudioSound contact;

  /// Heard while it travels. For a tool that rubs, the two light grains
  /// come first, then the two pressed ones.
  final List<StudioSound> grains;

  /// Heard as long as the tool is pressed, whether the hand moves or not.
  final bool held;

  /// Heard one by one, each time the tool has gone a step further.
  final bool steps;

  /// The voice of a trait drawn with [tool].
  static SoundVoice of(BrushTool tool) => switch (tool) {
    BrushTool.round => brush,
    BrushTool.felt => felt,
    BrushTool.calligraphy => nib,
    BrushTool.chalk => chalk,
    BrushTool.airbrush => airbrush,
    BrushTool.rainbow => rainbow,
    BrushTool.grass => grass,
    BrushTool.bricks => bricks,
    BrushTool.confetti => confetti,
  };
}

/// Plays the voice of the gesture that goes on, one gesture at a time. Times
/// are those of the pointer: the grains follow the hand, not a clock, except
/// for the breath of the airbrush, which keeps its own time while the hand
/// stays still.
class GestureSounds {
  GestureSounds(this._play, {bool? overlapping, math.Random? random})
    : overlapping = overlapping ?? !Platform.isWindows,
      _random = random ?? math.Random();

  final void Function(StudioSound sound) _play;
  final math.Random _random;

  /// Whether two sounds may play at once: the next grain then starts a
  /// little before the last one ends, and the two are heard as one. Where a
  /// new sound cuts the one that plays (winmm, on Windows), the next one
  /// waits for the end of the last, which would otherwise click.
  final bool overlapping;

  /// How long two grains overlap, where they may.
  static const overlap = Duration(milliseconds: 45);

  /// The silence between two grains where they may not overlap.
  static const pause = Duration(milliseconds: 6);

  /// How far the pointer travels, in logical pixels, for one more grain: a
  /// hand that stays where it is plays nothing more.
  static const travelled = 6.0;

  /// Up to this speed, in logical pixels per second, the hand is light; from
  /// the next one on, it presses.
  static const slow = 150.0;
  static const quick = 900.0;

  /// The shortest time between two steps of the magic.
  static const shortestStep = Duration(milliseconds: 110);

  SoundVoice? _voice;
  Duration _due = Duration.zero;
  Offset _at = Offset.zero;
  Duration? _seen;
  double _travel = 0;
  double _speed = 0;
  int? _pressure;
  double _step = 0;
  StudioSound? _last;
  Timer? _breath;

  /// The voice of the gesture that goes on, or null.
  SoundVoice? get voice => _voice;

  /// How light or pressed the gesture is, from 0 to 1: the speed of the
  /// hand and, from a stylus that measures it, the pressure.
  double get intensity {
    final hand = ((_speed - slow) / (quick - slow)).clamp(0.0, 1.0);
    final pressure = _pressure;
    return pressure == null ? hand : (hand + pressure / 255) / 2;
  }

  /// The tool touches the sheet at [at], at the time [time] of the pointer:
  /// its contact is heard. [pressure] is that of a stylus, from 1 to 255;
  /// [step] how far the tool goes, in logical pixels, from one step of the
  /// magic to the next.
  void touch(
    SoundVoice voice,
    Offset at,
    Duration time, {
    int? pressure,
    double step = 48,
  }) {
    lift();
    _voice = voice;
    _at = at;
    _seen = time;
    _travel = 0;
    _speed = 0;
    _pressure = pressure;
    _step = step;
    _sound(voice.contact);
    _due = time + _after(voice.contact);
    if (voice.held) _breathe(_after(voice.contact));
  }

  /// The pointer is at [at], at the time [time]: a grain, or a step, is
  /// heard when the last one is nearly over and the hand has gone far
  /// enough since.
  void travel(Offset at, Duration? time, {int? pressure}) {
    final voice = _voice;
    if (voice == null) return;
    final moved = (at - _at).distance;
    _at = at;
    _travel += moved;
    if (pressure != null) _pressure = pressure;
    if (time == null) return;
    final seen = _seen;
    _seen = time;
    if (seen != null && time > seen) {
      final speed =
          moved * Duration.microsecondsPerSecond / (time - seen).inMicroseconds;
      _speed = _speed == 0 ? speed : _speed * 0.7 + speed * 0.3;
    }
    // Only a hand that moves now is heard: what it went before it stopped
    // plays nothing once it has stopped.
    if (voice.held || time < _due || moved == 0) return;
    if (voice.steps) {
      if (_travel < _step) return;
      final next = _choose(voice.grains);
      _sound(next);
      final after = _after(next);
      _due = time + (after > shortestStep ? after : shortestStep);
    } else {
      if (_travel < travelled) return;
      final next = _choose(_pool(voice));
      _sound(next);
      _due = time + _after(next);
    }
    _travel = 0;
  }

  /// The tool leaves the sheet: what plays ends by itself, nothing follows.
  void lift() {
    _breath?.cancel();
    _breath = null;
    _voice = null;
  }

  void dispose() => lift();

  // The grains a gesture may play now: three of the four, the light ones
  // with one pressed when it is light, the other way round when it presses.
  List<StudioSound> _pool(SoundVoice voice) {
    final grains = voice.grains;
    if (grains.length < 4) return grains;
    return intensity < 0.5 ? grains.sublist(0, 3) : grains.sublist(1);
  }

  // Never the same twice in a row.
  StudioSound _choose(List<StudioSound> pool) {
    final others = [
      for (final sound in pool)
        if (sound != _last) sound,
    ];
    final from = others.isEmpty ? pool : others;
    return from[_random.nextInt(from.length)];
  }

  // When the sound after [sound] may start.
  Duration _after(StudioSound sound) =>
      overlapping ? sound.length - overlap : sound.length + pause;

  void _breathe(Duration after) {
    _breath = Timer(after, () {
      final voice = _voice;
      if (voice == null || !voice.held) return;
      final next = _choose(voice.grains);
      _sound(next);
      _breathe(_after(next));
    });
  }

  void _sound(StudioSound sound) {
    _last = sound;
    _play(sound);
  }
}

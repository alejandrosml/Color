// SPDX-License-Identifier: MIT
// When the decor stands still (Color 1.4).
//
// Around the sheet, the decor stops where it is after two minutes without a
// touch, a click, a move of the mouse or a key, and goes on from there at
// the first one: nobody watches it then, and a computer that draws nothing
// spends nothing. It stops as well while the system asks the programs to
// save energy — Low Power Mode of the Mac, the iPhone and the iPad, or
// their processor too hot; the battery saver of Windows — and goes on when
// the system no longer asks.
//
// The decor that is looked at (« Regarder ») is what the child watches: it
// waits for no gesture, and only beats more slowly while the system saves
// energy (decor_view.dart).
//
// Nothing is asked of the system but its state: Dart reads it through the
// functions of the system itself, every half minute while a decor is shown
// and when Color comes back in front. Android and Linux say nothing here:
// there the decor moves as the options say.
import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// For tests: what the system says of its energy, in place of the system.
@visibleForTesting
bool Function()? debugEnergySaving;

/// What stops the decors of Color, for all of them at once.
class DecorRest with WidgetsBindingObserver {
  DecorRest._();

  static final instance = DecorRest._();

  /// How long without a gesture before the decor around the sheet stops.
  static const idleAfter = Duration(minutes: 2);

  /// How often the quiet is counted: the decor stops between two minutes
  /// and two minutes and ten seconds after the last gesture.
  static const tick = Duration(seconds: 10);

  /// How often the energy of the system is read, in ticks.
  static const _ticksPerReading = 3;

  /// No gesture for [idleAfter]; false again at the next one.
  final idle = ValueNotifier<bool>(false);

  /// The system asks the programs to save energy.
  final saving = ValueNotifier<bool>(false);

  /// Either of them changes.
  late final Listenable changes = Listenable.merge([idle, saving]);

  int _decors = 0;
  Timer? _ticker;
  Duration _quiet = Duration.zero;
  bool _stirred = false;
  int _untilReading = 0;
  bool _inFront = true;

  /// A decor is shown: the first one starts the watch.
  void attach() {
    if (_decors++ > 0) return;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _inFront = state == null || state == AppLifecycleState.resumed;
    _quiet = Duration.zero;
    _stirred = false;
    idle.value = false;
    _readEnergy();
    _start();
  }

  /// A decor goes: the last one stops the watch.
  void detach() {
    if (_decors == 0 || --_decors > 0) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    HardwareKeyboard.instance.removeHandler(_onKey);
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _ticker = null;
  }

  void _onPointer(PointerEvent event) => _stir();

  bool _onKey(KeyEvent event) {
    _stir();
    // The key goes on to whatever it is for.
    return false;
  }

  // A gesture: the quiet starts again, and a decor that stood still moves
  // on at once.
  void _stir() {
    _stirred = true;
    if (!idle.value) return;
    _quiet = Duration.zero;
    _stirred = false;
    idle.value = false;
    _readEnergy();
    _start();
  }

  void _start() {
    if (!_inFront || _decors == 0) return;
    _ticker ??= Timer.periodic(tick, (_) => _count());
  }

  void _count() {
    if (_stirred) {
      _stirred = false;
      _quiet = Duration.zero;
    } else {
      _quiet += tick;
    }
    if (--_untilReading <= 0) _readEnergy();
    if (_quiet >= idleAfter) {
      idle.value = true;
      // Nothing to count until the next gesture.
      _ticker?.cancel();
      _ticker = null;
    }
  }

  /// Reads the energy of the system again (also for tests).
  void readEnergy() => _readEnergy();

  void _readEnergy() {
    _untilReading = _ticksPerReading;
    saving.value = systemSavesEnergy();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inFront = state == AppLifecycleState.resumed;
    if (inFront == _inFront) return;
    _inFront = inFront;
    if (inFront) {
      // Back in front: the person is there, and the system may have
      // changed its mind while Color waited behind.
      _quiet = Duration.zero;
      _stirred = false;
      idle.value = false;
      _readEnergy();
      _start();
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }
}

/// Whether the system asks the programs to save energy now; false where
/// Color cannot tell.
bool systemSavesEnergy() {
  final debug = debugEnergySaving;
  if (debug != null) return debug();
  try {
    if (Platform.isWindows) return _windowsSaves();
    if (Platform.isMacOS || Platform.isIOS) return _appleSaves();
  } catch (_) {
    // A system older than what is asked of it: it says nothing.
  }
  return false;
}

// ---- Windows: GetSystemPowerStatus, whose fourth byte says whether the
// battery saver is on (bit 0).

final class _PowerStatus extends Struct {
  @Uint8()
  external int acLine;
  @Uint8()
  external int battery;
  @Uint8()
  external int batteryPercent;
  @Uint8()
  external int saver;
  @Uint32()
  external int batteryLife;
  @Uint32()
  external int batteryFullLife;
}

// Looked up at its first use, as every top-level variable.
final _getPowerStatus = DynamicLibrary.open('kernel32.dll')
    .lookupFunction<
      Int32 Function(Pointer<_PowerStatus>),
      int Function(Pointer<_PowerStatus>)
    >('GetSystemPowerStatus');

bool _windowsSaves() {
  final status = calloc<_PowerStatus>();
  try {
    return _getPowerStatus(status) != 0 && status.ref.saver & 1 == 1;
  } finally {
    calloc.free(status);
  }
}

// ---- The Mac, the iPhone and the iPad: [NSProcessInfo processInfo], its
// isLowPowerModeEnabled and its thermalState (serious, 2, or critical, 3),
// each asked only of a system that answers it.

typedef _Id = Pointer<Void>;

final class _Apple {
  _Apple() {
    final process = DynamicLibrary.process();
    _class = process
        .lookupFunction<
          _Id Function(Pointer<Utf8>),
          _Id Function(Pointer<Utf8>)
        >('objc_getClass');
    _selector = process
        .lookupFunction<
          _Id Function(Pointer<Utf8>),
          _Id Function(Pointer<Utf8>)
        >('sel_registerName');
    _responds = process
        .lookupFunction<Uint8 Function(_Id, _Id), int Function(_Id, _Id)>(
          'class_respondsToSelector',
        );
    _object = process
        .lookupFunction<_Id Function(_Id, _Id), _Id Function(_Id, _Id)>(
          'objc_msgSend',
        );
    _yes = process
        .lookupFunction<Uint8 Function(_Id, _Id), int Function(_Id, _Id)>(
          'objc_msgSend',
        );
    _integer = process
        .lookupFunction<IntPtr Function(_Id, _Id), int Function(_Id, _Id)>(
          'objc_msgSend',
        );
  }

  late final _Id Function(Pointer<Utf8>) _class;
  late final _Id Function(Pointer<Utf8>) _selector;
  late final int Function(_Id, _Id) _responds;
  late final _Id Function(_Id, _Id) _object;
  late final int Function(_Id, _Id) _yes;
  late final int Function(_Id, _Id) _integer;

  _Id named(String name, _Id Function(Pointer<Utf8>) find) {
    final text = name.toNativeUtf8();
    try {
      return find(text);
    } finally {
      calloc.free(text);
    }
  }

  AppleEnergyReadings? readings() {
    final processInfo = named('NSProcessInfo', _class);
    if (processInfo == nullptr) return null;
    final info = _object(processInfo, named('processInfo', _selector));
    if (info == nullptr) return null;
    final lowPower = named('isLowPowerModeEnabled', _selector);
    final thermal = named('thermalState', _selector);
    final answersLowPower = _responds(processInfo, lowPower) != 0;
    final answersThermal = _responds(processInfo, thermal) != 0;
    return (
      answersLowPower: answersLowPower,
      lowPower: answersLowPower && _yes(info, lowPower) != 0,
      answersThermal: answersThermal,
      thermal: answersThermal ? _integer(info, thermal) : 0,
    );
  }

  bool saves() {
    final read = readings();
    return read != null && (read.lowPower || read.thermal >= 2);
  }
}

/// What NSProcessInfo answers: whether it knows each question, the low
/// power mode, and the thermal state (0 nominal, 1 fair, 2 serious,
/// 3 critical).
typedef AppleEnergyReadings = ({
  bool answersLowPower,
  bool lowPower,
  bool answersThermal,
  int thermal,
});

final _apple = _Apple();

bool _appleSaves() => _apple.saves();

/// For the test of a real Mac: what [systemSavesEnergy] reads there, to be
/// compared with what the system answers when asked another way. Null where
/// the system is not Apple's, or where its functions cannot be found.
AppleEnergyReadings? debugAppleEnergyReadings() {
  if (!Platform.isMacOS && !Platform.isIOS) return null;
  try {
    return _apple.readings();
  } catch (_) {
    return null;
  }
}

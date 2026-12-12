// SPDX-License-Identifier: MIT
// The energy saving that stops the decor, read on a real Mac (Color 1.4).
//
// decor_gaze_test.dart tries what the decor does while the system saves
// energy, with debugEnergySaving in place of the system. Here the system
// itself is read: what Dart reads through objc_msgSend — the low power mode
// and the thermal state of NSProcessInfo — must be what macOS answers when
// it is asked another way, by JavaScript for Automation (the same
// NSProcessInfo, without Dart), and by pmset for the low power mode.
// Skipped elsewhere. The readings are written in the output of the tests,
// which the journal of « Construire Color pour Mac » keeps.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:edupaint_flutter_study/decor_rest.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Answer = ({bool? lowPower, int? thermal, String text});

/// What macOS answers to JavaScript for Automation.
_Answer _askedByScript() {
  const script = r'''
ObjC.import('Foundation');
var p = $.NSProcessInfo.processInfo;
var low = p.isLowPowerModeEnabled;
var thermal = p.thermalState;
JSON.stringify({low: typeof low === 'boolean' ? low : null,
                thermal: typeof thermal === 'number' ? thermal : null});
''';
  try {
    final run = Process.runSync('/usr/bin/osascript', [
      '-l',
      'JavaScript',
      '-e',
      script,
    ]);
    final out = '${run.stdout}'.trim();
    if (run.exitCode != 0) {
      return (lowPower: null, thermal: null, text: 'erreur ${run.stderr}');
    }
    final said = jsonDecode(out) as Map<String, Object?>;
    return (
      lowPower: said['low'] as bool?,
      thermal: (said['thermal'] as num?)?.toInt(),
      text: out,
    );
  } catch (error) {
    return (lowPower: null, thermal: null, text: 'erreur $error');
  }
}

/// The low power mode as pmset shows it: « lowpowermode », or « powermode »
/// on a Mac that also has a high power mode (0 automatic, 1 low, 2 high).
_Answer _askedByPmset() {
  try {
    final run = Process.runSync('/usr/bin/pmset', ['-g']);
    final line = RegExp(
      r'^\s*((?:low)?powermode)\s+(\d+)',
      multiLine: true,
    ).firstMatch('${run.stdout}');
    if (line == null) {
      return (lowPower: null, thermal: null, text: 'pas de mode économie');
    }
    return (
      lowPower: line.group(2) == '1',
      thermal: null,
      text: '${line.group(1)} ${line.group(2)}',
    );
  } catch (error) {
    return (lowPower: null, thermal: null, text: 'erreur $error');
  }
}

bool _savesFrom(AppleEnergyReadings read) => read.lowPower || read.thermal >= 2;

void main() {
  test('on a Mac, the energy saving Color reads is what macOS says', () {
    // Color has Foundation, as every application of the Mac; the runner
    // of the tests may not have loaded it yet.
    DynamicLibrary.open(
      '/System/Library/Frameworks/Foundation.framework/Foundation',
    );
    final first = debugAppleEnergyReadings();
    expect(first, isNotNull, reason: 'NSProcessInfo, depuis Dart');
    final saves = systemSavesEnergy();
    final script = _askedByScript();
    final power = _askedByPmset();
    // The thermal state may change between two readings.
    final second = debugAppleEnergyReadings()!;

    // ignore: avoid_print
    print(
      'Économie d’énergie du Mac — lue par Color : mode économie '
      '${first!.lowPower ? 'oui' : 'non'}, état thermique ${first.thermal}'
      ' (puis ${second.lowPower ? 'oui' : 'non'}, ${second.thermal}) ; '
      'JavaScript : ${script.text} ; pmset : ${power.text} ; '
      'le décor s’arrête : ${saves ? 'oui' : 'non'}',
    );

    // Color asks macOS 26.6 at least, which answers both questions.
    expect(first.answersLowPower, isTrue);
    expect(first.answersThermal, isTrue);
    expect(first.thermal, inInclusiveRange(0, 3));
    expect(saves, anyOf(_savesFrom(first), _savesFrom(second)));
    if (script.lowPower != null) {
      expect(script.lowPower, anyOf(first.lowPower, second.lowPower));
    } else if (power.lowPower != null) {
      expect(power.lowPower, anyOf(first.lowPower, second.lowPower));
    }
    if (script.thermal != null) {
      expect(script.thermal, anyOf(first.thermal, second.thermal));
    }
  }, skip: !Platform.isMacOS);
}

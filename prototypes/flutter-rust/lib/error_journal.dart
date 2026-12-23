// SPDX-License-Identifier: MIT
// The journal of the errors: what went wrong in Color without anyone having
// foreseen it, kept on the device for an adult who asks for help. Nothing of
// it is ever sent.
//
// A small file beside the options, erreurs.json; without it, the journal
// lasts as long as the session. It holds the last errors, each once, with how
// many times it came back; never a path, the name of a drawing nor what a
// drawing says: those are taken out before anything is kept.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'file_operation_cleanup_exception.dart';
import 'small_file.dart';

/// The journal of the running application. Without main(), as in a test, it
/// is kept nowhere.
ErrorJournal errorJournal = ErrorJournal();

/// One error, and how many times it came back.
class NotedError {
  NotedError({
    required this.at,
    required this.color,
    required this.system,
    required this.text,
    required this.trace,
    this.times = 1,
  });

  /// The last time that it came.
  DateTime at;
  int times;

  /// The version of Color, and the system it ran on.
  final String color;
  final String system;
  final String text;
  final List<String> trace;

  static final _number = RegExp(r'\d+');
  // Where a function was loaded: another place at each launch.
  static final _address = RegExp(r'\babs [0-9a-f]+ ?');

  /// The same error: the numbers of its text aside, from the same place. Of
  /// one that was caught and shown, the first lines are the way to here.
  late final _identity = [
    color,
    text.replaceAll(_number, '#'),
    ...trace
        .where((line) => line.startsWith('#'))
        .take(5)
        .map((line) => line.replaceAll(_address, '')),
  ].join('\n');

  Map<String, Object> toJson() => {
    'date': _written(at),
    'fois': times,
    'color': color,
    'systeme': system,
    'texte': text,
    'trace': trace,
  };

  /// What a file says of an error; null when it says none.
  static NotedError? fromJson(Object? json) {
    if (json is! Map) return null;
    final at = DateTime.tryParse('${json['date']}');
    final text = json['texte'];
    if (at == null || text is! String) return null;
    String said(String key) {
      final value = json[key];
      return value is String ? _clip(value, ErrorJournal._lineLimit) : '';
    }

    final times = json['fois'];
    final trace = json['trace'];
    return NotedError(
      at: at,
      times: times is int && times > 0 ? times : 1,
      color: said('color'),
      system: said('systeme'),
      text: _clip(text, ErrorJournal._textLimit),
      trace: [
        if (trace is List)
          for (final line in trace.take(ErrorJournal._traceLimit + 2))
            if (line is String) _clip(line, ErrorJournal._lineLimit),
      ],
    );
  }

  static String _written(DateTime at) => at.toIso8601String().split('.').first;

  /// For who reads it, the same in every language.
  @override
  String toString() => [
    [
      _written(at).replaceFirst('T', ' '),
      if (color.isNotEmpty) 'Color $color',
      if (system.isNotEmpty) system,
      if (times > 1) '× $times',
    ].join(' · '),
    text,
    ...trace,
  ].join('\n');
}

class ErrorJournal {
  /// Kept in [file] once it is found and read, in memory until then and
  /// without it.
  ErrorJournal({
    Future<SmallFile>? file,
    this.version = '',
    this._system,
    this._clock = DateTime.now,
    this._rest = const Duration(seconds: 2),
  }) {
    ready = file == null ? Future<void>.value() : _open(file);
  }

  /// The journal of Color's own folder.
  ErrorJournal.inColorFolder({String version = ''})
    : this(
        file: SmallFile.inColorFolder('erreurs.json', maxBytes: maxBytes),
        version: version,
      );

  /// As many errors as this, in a file no larger than this: the oldest go
  /// first.
  static const capacity = 20;
  static const maxBytes = 32 * 1024;

  static const _textLimit = 600;
  static const _lineLimit = 200;
  static const _traceLimit = 12;

  /// The file is written at most this seldom while errors go on.
  static const _longestRest = Duration(minutes: 5);

  final String version;
  String? _system;
  final DateTime Function() _clock;

  /// Done once the file has been read; never fails.
  late final Future<void> ready;

  SmallFile? _file;
  final _errors = <NotedError>[];

  // What was noted since the launch, by what it said before it was looked
  // at: an error that comes back at each frame costs a comparison.
  final _seen = <String, NotedError>{};

  /// The errors, the latest first.
  List<NotedError> get errors => List.unmodifiable(_errors.reversed);

  /// The whole journal, as an adult reads it and copies it.
  String get text => _errors.reversed.join('\n\n');

  /// Keeps [error]. Never throws and never waits: it is called in the middle
  /// of what has just failed, and perhaps at every frame.
  void note(Object error, [StackTrace? stack]) {
    try {
      var told = '…';
      try {
        told = _told(error);
      } catch (_) {
        // An error that cannot even say what it is: its place remains.
      }
      told = _clip(told, _textLimit * 4);
      final trace = _clip(
        // An exception that was caught and shown has no trace: the place
        // that noted it says where.
        '${stack ?? (error is Error ? error.stackTrace : null) ?? StackTrace.current}',
        _lineLimit * _traceLimit * 2,
      );
      final raw = '$told\n$trace';
      final now = _clock();
      final known = _seen[raw];
      if (known != null) {
        known
          ..times += 1
          ..at = now;
        _errors
          ..remove(known)
          ..add(known);
      } else {
        if (_seen.length >= capacity * 2) _seen.clear();
        _seen[raw] = _add(
          NotedError(
            at: now,
            color: version,
            system: _system ??= _systemOfDevice(),
            text: _clip(
              withoutPersonal(told, code: _isOfCode(error, told)).trim(),
              _textLimit,
            ),
            trace: usefulTrace(trace),
          ),
        );
      }
      _changed = true;
      _plan();
    } catch (_) {
      // The journal is a help: it never adds an error to an error.
    }
  }

  /// Forgets every error, on the device too.
  Future<void> clear() async {
    void forget() {
      _errors.clear();
      _seen.clear();
    }

    forget();
    if (_file == null) {
      // The file may still be on its way, with its errors.
      await ready;
      forget();
    }
    _changed = true;
    await _save();
  }

  NotedError _add(NotedError noted) {
    for (final kept in _errors) {
      if (kept._identity != noted._identity) continue;
      kept.times += noted.times;
      if (noted.at.isAfter(kept.at)) kept.at = noted.at;
      _errors
        ..remove(kept)
        ..add(kept);
      return kept;
    }
    _errors.add(noted);
    if (_errors.length > capacity) _errors.removeAt(0);
    return noted;
  }

  Future<void> _open(Future<SmallFile> found) async {
    try {
      final file = await found;
      final json = await file.read().timeout(SmallFile.patience);
      // What was noted while the file was looked for comes after what it
      // holds. A file that is not understood is replaced: nothing of a child
      // is in it.
      final noted = [..._errors];
      _errors.clear();
      _seen.clear();
      if (json case {'erreurs': final List<Object?> kept}) {
        kept.map(NotedError.fromJson).nonNulls.forEach(_add);
      }
      noted.forEach(_add);
      _file = file;
      if (_changed) _plan();
    } catch (_) {
      // No folder: the journal lasts as long as the session.
    }
  }

  bool _changed = false;
  bool _planned = false;
  Duration _rest;
  Future<void> _saving = Future<void>.value();
  // Since the last write; stopped before the first one.
  final _sinceSaved = Stopwatch();

  // The first error is written at once, with those of the same moment, and
  // the next ones after a rest that doubles at each write: an error at every
  // frame neither slows Color down nor wears the disk out.
  void _plan() {
    if (_file == null || _planned) return;
    _planned = true;
    final left = _sinceSaved.isRunning
        ? _rest - _sinceSaved.elapsed
        : Duration.zero;
    Timer(left.isNegative ? Duration.zero : left, () async {
      await _save();
      _planned = false;
      if (_changed) _plan();
    });
  }

  // One write at a time.
  Future<void> _save() => _saving = _saving.then((_) async {
    final file = _file;
    if (file == null || !_changed) return;
    _changed = false;
    try {
      if (_errors.isNotEmpty) {
        await file.write(_bounded());
      } else if (await file.exists) {
        await file.file.delete();
      }
    } catch (_) {
      // A full disk, a folder that cannot be written: the next error tries
      // again.
    }
    if (_sinceSaved.isRunning) _rest *= 2;
    if (_rest > _longestRest) _rest = _longestRest;
    _sinceSaved
      ..reset()
      ..start();
  });

  Map<String, Object> _bounded() {
    while (true) {
      final json = {
        'version': 1,
        'erreurs': [for (final error in _errors) error.toJson()],
      };
      if (_errors.length < 2 || SmallFile.sizeOf(json) <= maxBytes) return json;
      _errors.removeAt(0);
    }
  }

  static String _systemOfDevice() {
    final name = Platform.operatingSystem;
    final version = Platform.operatingSystemVersion;
    // « Linux 6.8 » names itself; « Version 15.1 » does not.
    final named = version.toLowerCase().startsWith(name);
    return _clip(withoutPersonal(named ? version : '$name $version'), 120);
  }
}

/// What [error] says, without the values that some errors quote: they are the
/// words of a child, or the content of a file.
String _told(Object error) => switch (error) {
  FileOperationCleanupException(:final primaryError) => _told(primaryError),
  FileSystemException(:final path?) when path.isNotEmpty => '$error'.replaceAll(
    path,
    '…',
  ),
  FormatException(:final message) => 'FormatException: $message',
  PlatformException(:final code, :final message) =>
    'PlatformException($code): ${message ?? ''}',
  RangeError() => '$error',
  ArgumentError(:final Object? message, :final name) =>
    'Invalid argument${name == null ? '' : ' ($name)'}: ${message ?? ''}',
  _ => '$error',
};

String _clip(String text, int most) {
  if (text.length <= most) return text;
  // Never between the two halves of a character.
  final end = (text.codeUnitAt(most - 1) & 0xfc00) == 0xd800 ? most - 1 : most;
  return text.substring(0, end);
}

// The file of a program, with the folder that holds it.
final _codePath = RegExp(
  r'(?:file://|(?<![\p{L}\p{N}_.\-/…])/|(?<!\p{L})[A-Za-z]:[\\/])'
  r'[^\s()]*[\\/]([\w.\-]+\.dart)\b',
  unicode: true,
);

// Any other path or address. A name may hold spaces, quotes and brackets:
// everything goes, up to the end of the line or the reason of the system.
final _path = RegExp(
  r'(?:[A-Za-z][A-Za-z0-9+.\-]*://|(?<!\p{L})[A-Za-z]:[\\/]|\\\\|~/|'
  r'(?<![\p{L}\p{N}_.\-/…])/(?=[^\s/]))'
  r'[^\n]*?(?=\s*\(OS Error:|$)',
  multiLine: true,
  unicode: true,
);

// What a parser quotes of the text that it refused.
final _excerpt = RegExp(r'(\(at (?:line \d+, )?character \d+\))\n[\s\S]*');

// What stands between quotes, from the first to the last of the line: the
// system writes « Le fichier « Mon chat » n’existe pas » in its own language,
// and a name may hold quotes too.
final _quoted = RegExp(
  r'''(?:["“”„«‹「『‘]|(?<![\p{L}\p{N}])')'''
  r'''(?:[^\n]*(?:["“”„»›」』]|['’](?![\p{L}\p{N}]))|[^\n]*)''',
  multiLine: true,
  unicode: true,
);

// The same in an error of the language itself, which quotes names of the
// program between ' ' and values between " ".
final _value = RegExp(r'"(?:[^"\\\n]|\\.)*(?:"|$)', multiLine: true);
final _name = RegExp(
  r"(?<![\p{L}\p{N}])'([^\n]*?)(?:'(?![\p{L}\p{N}])|$)",
  multiLine: true,
  unicode: true,
);

// The name of a type, of a function or of a file of a program.
final _ofCode = RegExp(
  r'^(?:[\w$.]+(?:<[\w$.<>?, ]*>)?[?=]?|package:[\w/.\-]+)$',
);

// A file with a name and no folder: where the name begins cannot be told.
// « org.edupaint/files » is a channel.
final _named = RegExp(
  r'^([^:\n]*?: )?[^\n]*(?<!\borg)\.(?:edupaint|svg|png|jpe?g|gif|mp4|mov|'
  r'webp|heic|tiff?|bmp|pdf|zip)\b[^\n]*',
  multiLine: true,
  caseSensitive: false,
);

/// Whether [error], which says [told], is one that the language makes: nobody
/// wrote its words.
bool _isOfCode(Object error, String told) =>
    error is TypeError ||
    error is NoSuchMethodError ||
    error is AssertionError ||
    // Its class is not public.
    told.startsWith('LateInitializationError');

/// [text] without what belongs to somebody: the paths, which name the user
/// of the computer and the drawing, and what is quoted. [code]: an error of
/// the language itself, whose quotes hold the names of types and functions.
@visibleForTesting
String withoutPersonal(String text, {bool code = false}) {
  final places = text
      .replaceAll('\r', '')
      .replaceFirstMapped(_excerpt, (match) => match[1]!)
      .replaceAllMapped(_codePath, (match) => '…/${match[1]}')
      .replaceAll(_path, '…');
  final unquoted = code
      ? places
            .replaceAll(_value, '“…”')
            .replaceAllMapped(
              _name,
              (match) => _ofCode.hasMatch(match[1]!) ? match[0]! : '“…”',
            )
      : places.replaceAll(_quoted, '“…”');
  return unquoted.replaceAllMapped(_named, (match) => '${match[1] ?? ''}…');
}

/// The first lines of [trace] that help: the four places nearest to the
/// error, then those of Color only. A version of the stores writes numbers in
/// place of names: the two lines that say of which build they are are kept.
@visibleForTesting
List<String> usefulTrace(String trace) {
  final useful = <String>[];
  var places = 0;
  for (final line in trace.split('\n')) {
    final said = line.trim();
    if (said.startsWith('os: ') || said.startsWith('build_id: ')) {
      useful.add(_clip(said, ErrorJournal._lineLimit));
      continue;
    }
    if (!said.startsWith('#') ||
        // The way to the journal itself.
        said.contains('/error_journal.dart') ||
        said.contains('/studio_problem.dart')) {
      continue;
    }
    if (places >= 4 &&
        !said.contains('package:edupaint_flutter_study/') &&
        !said.contains(' abs ')) {
      continue;
    }
    useful.add(
      _clip(
        said
            .replaceAllMapped(_codePath, (match) => '…/${match[1]}')
            .replaceAll(_path, '…'),
        ErrorJournal._lineLimit,
      ),
    );
    if (++places >= ErrorJournal._traceLimit) break;
  }
  return useful;
}

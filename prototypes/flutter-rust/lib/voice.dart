// SPDX-License-Identifier: MIT
// « Color parle » (Color 1.5): for a child who does not read yet, the voice
// of the device says the name of what is pressed, or of what the pointer
// rests on, the advice of a tool, what a dialog asks, the card of an animal.
//
// Nothing leaves the device: the voice is the one of the system, asked on
// the device itself. An adult switches it on in « Options »; off, nothing
// here runs.
//
// The names are those that a screen reader is given (hands_free.dart): what
// has a name for VoiceOver has one here, without a second list of words.
import 'dart:async';
import 'dart:isolate';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;

import 'hands_free.dart';
import 'language.dart';
import 'rust_document.dart';
import 'studio_options.dart';

/// What says a sentence aloud.
abstract interface class SpeakingVoice {
  /// Whether the device has a voice for [language].
  Future<bool> ready(AppLanguage language);

  /// Says [text], in place of what was being said; never throws.
  void say(String text, AppLanguage language);

  void stop();
}

/// A studio that does not speak: tests, and whoever builds a studio without
/// saying otherwise.
class SilentVoice implements SpeakingVoice {
  const SilentVoice();
  @override
  Future<bool> ready(AppLanguage language) async => false;
  @override
  void say(String text, AppLanguage language) {}
  @override
  void stop() {}
}

/// The voice of the running application: that of the core on Windows and
/// Linux, that of the runner elsewhere.
class SystemVoice implements SpeakingVoice {
  SystemVoice({
    MethodChannel? channel,
    Future<int> Function(int language)? coreReady,
    int Function(int language, String text)? coreSay,
    void Function()? coreStop,
  }) : _channel = channel ?? const MethodChannel('org.edupaint/voice'),
       _coreReady = coreReady ?? _ready,
       _coreSay = coreSay ?? RustDocument.voiceSay,
       _coreStop = coreStop ?? RustDocument.voiceStop;

  final MethodChannel _channel;
  final Future<int> Function(int language) _coreReady;
  final int Function(int language, String text) _coreSay;
  final void Function() _coreStop;

  // The core said that it has no voice on this system: the runner speaks.
  bool _throughRunner = false;

  // Opening the voice of the system can take a second: not on the thread of
  // the interface.
  static Future<int> _ready(int language) =>
      Isolate.run(() => RustDocument.voiceReady(language));

  /// The number the core gives a language, and its name for the runners.
  static (int, String) _named(AppLanguage language) => switch (language) {
    AppLanguage.french => (0, 'fr-FR'),
    AppLanguage.english => (1, 'en-GB'),
    AppLanguage.spanish => (2, 'es-ES'),
    AppLanguage.portuguese => (3, 'pt-PT'),
  };

  @override
  Future<bool> ready(AppLanguage language) async {
    final (number, tag) = _named(language);
    try {
      final answer = await _coreReady(number);
      if (answer != 1) return answer == 0;
      _throughRunner = true;
      // A system that does not answer in time, as a simulator without its
      // speech service, has no voice.
      return await _channel
              .invokeMethod<bool>('ready', {'language': tag})
              .timeout(const Duration(seconds: 10)) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  void say(String text, AppLanguage language) {
    final (number, tag) = _named(language);
    try {
      if (!_throughRunner) {
        if (_coreSay(number, text) != 1) return;
        _throughRunner = true;
      }
      _channel
          .invokeMethod<bool>('say', {'text': text, 'language': tag})
          .then<void>((_) {}, onError: (_) {});
    } catch (_) {
      // One sentence lost.
    }
  }

  @override
  void stop() {
    try {
      if (!_throughRunner) return _coreStop();
      _channel.invokeMethod<void>('stop').then<void>((_) {}, onError: (_) {});
    } catch (_) {
      // Nothing to stop.
    }
  }
}

VoiceGuideState? _guide;

/// Says [text] when « Color parle » is on, after the name of what has just
/// been pressed; nothing otherwise.
void speak(String text) => _guide?._more(text);

/// A dialog that opens is read by the voice.
final voiceObserver = _DialogObserver();

class _DialogObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute && previousRoute != null) _guide?._dialogOpened();
  }
}

/// What appears by itself and is said when it does, and again when its words
/// change: a notice, an idea, the card of an animal.
class Spoken extends StatefulWidget {
  const Spoken({super.key, required this.text, required this.child});
  final String text;
  final Widget child;

  @override
  State<Spoken> createState() => _SpokenState();
}

class _SpokenState extends State<Spoken> {
  @override
  void initState() {
    super.initState();
    speak(widget.text);
  }

  @override
  void didUpdateWidget(Spoken oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) speak(widget.text);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Above the whole application, dialogs included.
class VoiceGuide extends StatefulWidget {
  const VoiceGuide({
    super.key,
    required this.options,
    required this.voice,
    required this.child,
  });
  final StudioOptionsStore options;
  final SpeakingVoice voice;
  final Widget child;

  @override
  State<VoiceGuide> createState() => VoiceGuideState();
}

@visibleForTesting
class VoiceGuideState extends State<VoiceGuide> {
  /// A pointer that stays this long on a button wants to know its name.
  static const rest = Duration(milliseconds: 650);

  /// How far it may tremble and still be at rest.
  static const _restReach = 18.0;

  /// What a press says and what follows from it are one sentence.
  static const _gather = Duration(milliseconds: 90);

  /// A dialog is read once it is there.
  static const _dialogTime = Duration(milliseconds: 380);
  static const _dialogWait = Duration(milliseconds: 120);
  static const _mostWaits = 8;

  /// The same name is not said twice in a row within this time: the pointer
  /// that rested on a button, then pressed it.
  static const _sameName = Duration(seconds: 4);

  /// A dialog that says more than this is only named.
  static const _longestDialog = 260;

  bool _on = false;
  SemanticsHandle? _semantics;
  Timer? _soon;
  Timer? _resting;

  // What the next sentence is made of.
  String? _name;
  final _texts = <String>[];
  bool _dialog = false;
  int _waits = 0;

  // The press going on.
  int? _pointer;
  Offset _pressedAt = Offset.zero;
  String? _pressed;

  Offset? _restsAt;
  String? _lastName;
  final _sinceName = Stopwatch();

  @override
  void initState() {
    super.initState();
    widget.options.addListener(_optionsChanged);
    _optionsChanged();
  }

  @override
  void didUpdateWidget(VoiceGuide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.options == widget.options) return;
    oldWidget.options.removeListener(_optionsChanged);
    widget.options.addListener(_optionsChanged);
    _optionsChanged();
  }

  @override
  void dispose() {
    widget.options.removeListener(_optionsChanged);
    _set(false);
    super.dispose();
  }

  void _optionsChanged() => _set(widget.options.value.speaks);

  void _set(bool on) {
    if (on == _on) return;
    _on = on;
    if (on) {
      _guide = this;
      _semantics = SemanticsBinding.instance.ensureSemantics();
      GestureBinding.instance.pointerRouter.addGlobalRoute(_heard);
      return;
    }
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_heard);
    _semantics?.dispose();
    _semantics = null;
    _soon?.cancel();
    _resting?.cancel();
    _name = null;
    _texts.clear();
    _dialog = false;
    if (_guide == this) _guide = null;
    widget.voice.stop();
  }

  RenderView get _view => RendererBinding.instance.renderViews.firstWhere(
    (view) => view.flutterView == View.of(context),
  );

  /// The name of what can be pressed at [place]: the smallest thing there.
  String? _nameAt(Offset place) {
    HandTarget? smallest;
    double area(HandTarget target) => target.rect.width * target.rect.height;
    for (final target in handTargets(_view)) {
      if (!target.rect.contains(place)) continue;
      if (smallest == null || area(target) < area(smallest)) smallest = target;
    }
    final name = spokenName(smallest?.label ?? '');
    return name.isEmpty ? null : name;
  }

  void _heard(PointerEvent event) {
    if (!mounted) return;
    switch (event) {
      case PointerDownEvent():
        _resting?.cancel();
        _restsAt = event.position;
        if (_pointer != null || event.buttons != kPrimaryButton) return;
        _pointer = event.pointer;
        _pressedAt = event.position;
        // Before the press changes what is there.
        _pressed = _nameAt(event.position);
      case PointerUpEvent() when event.pointer == _pointer:
        _pointer = null;
        final name = _pressed;
        _pressed = null;
        if (name == null) return;
        if ((event.position - _pressedAt).distance > kTouchSlop) return;
        _name = name;
        _plan(_gather);
      case PointerCancelEvent() when event.pointer == _pointer:
        _pointer = null;
        _pressed = null;
      case PointerHoverEvent():
        final at = _restsAt;
        if (at != null && (event.position - at).distance <= _restReach) {
          return;
        }
        _restsAt = event.position;
        _resting?.cancel();
        _resting = Timer(rest, () {
          if (!mounted || _soon?.isActive == true) return;
          final name = _nameAt(event.position);
          if (name == null) return;
          _name = name;
          _plan(Duration.zero);
        });
      default:
    }
  }

  void _more(String text) {
    if (!_on || text.trim().isEmpty) return;
    _texts.add(text.trim());
    _plan(_dialog ? _dialogTime : _gather);
  }

  void _dialogOpened() {
    _dialog = true;
    _waits = 0;
    _plan(_dialogTime);
  }

  void _plan(Duration wait) {
    _soon?.cancel();
    _soon = Timer(wait, () {
      if (!_dialog) return _say();
      // Once it has been painted: only then does it have its words.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _say())
        ..ensureVisualUpdate();
    });
  }

  void _say() {
    if (!mounted || !_on) return;
    final said = <String>[];
    final name = _name;
    if (_dialog) {
      final words = MaterialLocalizations.of(context);
      final (title, body) = spokenDialog(
        _view,
        unsaid: {words.alertDialogLabel, words.dialogLabel},
      );
      // A slow device: it is not there yet.
      if (title.isEmpty && _waits < _mostWaits) {
        _waits++;
        return _plan(_dialogWait);
      }
      said.add(title);
      final whole = body.join(' ');
      if (_texts.isEmpty && title.length + whole.length <= _longestDialog) {
        said.addAll(body);
      }
    } else if (name != null) {
      final again =
          name == _lastName &&
          _sinceName.isRunning &&
          _sinceName.elapsed < _sameName;
      if (!again && !_texts.any((text) => text.startsWith(name))) {
        said.add(name);
      }
      _lastName = name;
      _sinceName
        ..reset()
        ..start();
    }
    said.addAll(_texts);
    _name = null;
    _texts.clear();
    _dialog = false;
    final sentence = spokenSentence(said);
    if (sentence.isNotEmpty) widget.voice.say(sentence, appLanguage.value);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// What is said of a [label] written for a screen reader: what stands before
/// its « · », without the keys of its shortcut.
@visibleForTesting
String spokenName(String label) => label
    .split(' · ')
    .first
    .replaceAll(RegExp(r'\s*\([^)]*(?:⌘|⇧|⌥|⌃|Ctrl|Maj|Shift)[^)]*\)'), '')
    .trim();

/// [parts] as sentences: each ends as one, so that the voice breathes.
@visibleForTesting
String spokenSentence(Iterable<String> parts) => [
  for (final part in parts)
    if (part.trim().isNotEmpty)
      RegExp(r'[.!?…:»]$').hasMatch(part.trim())
          ? part.trim()
          : '${part.trim()}.',
].join(' ');

/// The title of the dialog on the screen, then what it says beside its
/// buttons, from top to bottom. [unsaid]: the system's own words for a
/// dialog, « Alerte », which name none.
@visibleForTesting
(String, List<String>) spokenDialog(
  RenderView view, {
  Set<String> unsaid = const {},
}) {
  final root = view.owner?.semanticsOwner?.rootSemanticsNode;
  if (root == null) return ('', const []);
  final found = <(Offset, String)>[];
  void visit(SemanticsNode node, Matrix4 toScreen) {
    if (node.isInvisible) return;
    final transform = node.transform;
    final here = transform == null
        ? toScreen
        : (toScreen.clone()..multiply(transform));
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    if (flags.isHidden) return;
    final merged = node.mergeAllDescendantsIntoThisNode;
    final said = merged ? data.label : node.label;
    if (!flags.isTextField &&
        !flags.isButton &&
        !data.hasAction(SemanticsAction.tap)) {
      final at = MatrixUtils.transformRect(here, node.rect).topLeft;
      for (final line in said.split('\n')) {
        final text = line.trim();
        if (text.isNotEmpty && !unsaid.contains(text)) found.add((at, text));
      }
    }
    if (merged) return;
    node.visitChildren((child) {
      visit(child, here);
      return true;
    });
  }

  visit(root, Matrix4.identity());
  // Those of one place stay in the order they were written.
  final order = [for (var i = 0; i < found.length; i++) i]
    ..sort((a, b) {
      final first = found[a].$1, second = found[b].$1;
      if ((first.dy - second.dy).abs() > 4) {
        return first.dy.compareTo(second.dy);
      }
      final across = first.dx.compareTo(second.dx);
      return across != 0 ? across : a.compareTo(b);
    });
  final texts = [for (final i in order) found[i].$2];
  return texts.isEmpty ? ('', const []) : (texts.first, texts.sublist(1));
}

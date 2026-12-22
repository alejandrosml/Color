// SPDX-License-Identifier: MIT
// « Pour toutes les mains » (Color 1.5): Color led without pressing a mouse
// nor touching the screen.
//
//  - A pointer that rests on a button or on the sheet clicks by itself: for
//    eyes that lead it, a mouse of the head, a hand that cannot press. It
//    rests in peace anywhere else.
//  - One or two switches lead everything: the buttons light up by groups,
//    then one by one, and on the sheet a rose of the winds leads the tool.
//
// Both stand above the whole application, dialogs included, and know the
// buttons by what a screen reader is told of them: whatever VoiceOver can
// press, a pointer at rest and a switch can press too, with the same name.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'language.dart';
import 'studio_colors.dart';
import 'studio_options.dart';

/// The sheet, as the studio lends it to the switches and to a pointer at
/// rest. Places are those of the whole application.
abstract interface class SheetPilot {
  /// The part of the application that hears the pointer for the sheet.
  RenderBox? get surface;

  /// The sheet that can be seen; null while nothing can be drawn.
  Rect? get sheet;

  /// Where the tool is, and whether it is on the paper.
  Offset get at;
  bool get down;

  /// A gesture begun with a click goes on with the pointer.
  bool get carries;

  /// The tool works by being put down, led and lifted, as a brush; the
  /// others do all they do in one press.
  bool get draws;

  void press();
  void lead(Offset by);
}

/// The studio on the screen, when there is one.
SheetPilot? sheetPilot;

/// Something that can be pressed, as a screen reader would be told of it.
@immutable
class HandTarget {
  const HandTarget(this.node, this.action, this.rect, this.label);
  final int node;
  final SemanticsAction action;
  final Rect rect;
  final String label;

  bool sameAs(HandTarget other) =>
      other.label == label && (other.rect.center - rect.center).distance < 4;
}

/// Everything that can be pressed now in [view], in no order.
List<HandTarget> handTargets(RenderView view) {
  final root = view.owner?.semanticsOwner?.rootSemanticsNode;
  if (root == null) return const [];
  final ratio = view.flutterView.devicePixelRatio;
  final screen = Offset.zero & (view.flutterView.physicalSize / ratio);
  final found = <HandTarget>[];
  void visit(SemanticsNode node, Matrix4 toScreen) {
    if (node.isInvisible) return;
    final transform = node.transform;
    final here = transform == null
        ? toScreen
        : (toScreen.clone()..multiply(transform));
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    if (flags.isHidden) return;
    final whole = MatrixUtils.transformRect(here, node.rect);
    final rect = Rect.fromLTRB(
      whole.left / ratio,
      whole.top / ratio,
      whole.right / ratio,
      whole.bottom / ratio,
    ).intersect(screen);
    // What closes a dialog or a panel by a press beside it is as large as
    // the screen: a pointer rests there in peace, and a switch has the
    // buttons of the dialog.
    final barrier =
        rect.width >= screen.width * .98 && rect.height >= screen.height * .98;
    final usable =
        !barrier &&
        rect.width >= 8 &&
        rect.height >= 8 &&
        flags.isEnabled != Tristate.isFalse;
    if (usable) {
      final label = _labelOf(data);
      if (data.hasAction(SemanticsAction.increase) ||
          data.hasAction(SemanticsAction.decrease)) {
        // A slider: less on its left, more on its right.
        found
          ..add(
            HandTarget(
              node.id,
              SemanticsAction.decrease,
              Rect.fromLTRB(rect.left, rect.top, rect.center.dx, rect.bottom),
              '$label −',
            ),
          )
          ..add(
            HandTarget(
              node.id,
              SemanticsAction.increase,
              Rect.fromLTRB(rect.center.dx, rect.top, rect.right, rect.bottom),
              '$label +',
            ),
          );
      } else if (data.hasAction(SemanticsAction.tap)) {
        // Chosen again, what is chosen already does what a long press does:
        // a colour opens its shades.
        final again =
            flags.isSelected == Tristate.isTrue &&
            data.hasAction(SemanticsAction.longPress);
        found.add(
          HandTarget(
            node.id,
            again ? SemanticsAction.longPress : SemanticsAction.tap,
            rect,
            label,
          ),
        );
      }
    }
    if (node.mergeAllDescendantsIntoThisNode) return;
    node.visitChildren((child) {
      visit(child, here);
      return true;
    });
  }

  visit(root, Matrix4.identity());
  return found;
}

String _labelOf(SemanticsData data) {
  final said = data.label.isNotEmpty ? data.label : data.tooltip;
  return said.replaceAll('\n', ', ');
}

/// [targets] put together as the eye sees them, in the order they are read.
List<List<HandTarget>> handGroups(List<HandTarget> targets) => [
  for (final cluster in handClusters(targets)) ...cluster,
];

/// What stands close is a cluster: a pebble, a rail, a panel. Each gives its
/// groups: one a line, cut where its buttons stand further apart, as at the
/// little bar between the tools and the colours, and none of more than
/// [most].
List<List<List<HandTarget>>> handClusters(
  List<HandTarget> targets, {
  int most = 6,
}) {
  final left = [...targets];
  final clusters = <List<HandTarget>>[];
  while (left.isNotEmpty) {
    final cluster = [left.removeLast()];
    for (var i = 0; i < cluster.length; i++) {
      final near = cluster[i].rect.inflate(9);
      left.removeWhere((other) {
        if (!near.overlaps(other.rect.inflate(9))) return false;
        cluster.add(other);
        return true;
      });
    }
    clusters.add(cluster);
  }
  Rect around(List<HandTarget> some) =>
      some.map((target) => target.rect).reduce((a, b) => a.expandToInclude(b));
  clusters.sort((a, b) {
    final first = around(a), second = around(b);
    final byLine = first.top.compareTo(second.top);
    return (first.top - second.top).abs() > 24
        ? byLine
        : first.left.compareTo(second.left);
  });
  List<List<HandTarget>> share(
    List<HandTarget> line,
    double Function(Rect before, Rect after) gap,
  ) {
    final gaps = [
      for (var i = 1; i < line.length; i++) gap(line[i - 1].rect, line[i].rect),
    ];
    final usual = gaps.isEmpty ? 0.0 : ([...gaps]..sort())[gaps.length ~/ 2];
    final parts = <List<HandTarget>>[
      [line.first],
    ];
    for (var i = 1; i < line.length; i++) {
      if (gaps[i - 1] > math.max(usual, 0) * 2 + 6) parts.add([]);
      parts.last.add(line[i]);
    }
    final shared = <List<HandTarget>>[];
    for (final part in parts) {
      final count = (part.length / most).ceil();
      var start = 0;
      for (var i = 0; i < count; i++) {
        final end = start + ((part.length - start) / (count - i)).ceil();
        shared.add(part.sublist(start, end));
        start = end;
      }
    }
    return shared;
  }

  double beside(Rect before, Rect after) => after.left - before.right;
  double under(Rect before, Rect after) => after.top - before.bottom;

  List<List<HandTarget>> groupsOf(List<HandTarget> cluster) {
    cluster.sort((a, b) => a.rect.center.dy.compareTo(b.rect.center.dy));
    final lines = <List<HandTarget>>[];
    for (final target in cluster) {
      final line = lines.isEmpty ? null : lines.last;
      if (line != null && target.rect.center.dy < line.first.rect.bottom) {
        line.add(target);
      } else {
        lines.add([target]);
      }
    }
    for (final line in lines) {
      line.sort((a, b) => a.rect.left.compareTo(b.rect.left));
    }
    // A rail, or a list of lines of one or two buttons: from top to bottom.
    if (lines.length > 1 && lines.every((line) => line.length <= 2)) {
      return share([for (final line in lines) ...line], under);
    }
    return [for (final line in lines) ...share(line, beside)];
  }

  return [for (final cluster in clusters) groupsOf(cluster)];
}

/// The places of the rose of the winds that leads the tool: put it down or
/// lift it, the eight winds, and back to the buttons.
enum RoseStep {
  press(null),
  north(Offset(0, -1)),
  northEast(Offset(.7071, -.7071)),
  east(Offset(1, 0)),
  southEast(Offset(.7071, .7071)),
  south(Offset(0, 1)),
  southWest(Offset(-.7071, .7071)),
  west(Offset(-1, 0)),
  northWest(Offset(-.7071, -.7071)),
  leave(null);

  const RoseStep(this.way);
  final Offset? way;
}

/// Everything [HandsFree] draws above the application.
@immutable
class HandsPicture {
  const HandsPicture({
    this.restsAt,
    this.rested = 0,
    this.lit,
    this.inGroup = false,
    this.name = '',
    this.rose,
    this.roseAt,
    this.leading = false,
    this.toolDown = false,
  });

  /// The pointer at rest, and the part of its time that has gone by.
  final Offset? restsAt;
  final double rested;

  /// What a switch would choose.
  final Rect? lit;
  final bool inGroup;
  final String name;

  /// The rose of the winds, around the tool.
  final RoseStep? rose;
  final Offset? roseAt;
  final bool leading;
  final bool toolDown;
}

class HandsFree extends StatefulWidget {
  const HandsFree({
    super.key,
    required this.options,
    this.onName,
    required this.child,
  });
  final StudioOptionsStore options;

  /// Told the name of what a switch lights up: « Color parle » says it.
  final ValueChanged<String>? onName;
  final Widget child;

  @override
  State<HandsFree> createState() => HandsFreeState();
}

@visibleForTesting
class HandsFreeState extends State<HandsFree>
    with SingleTickerProviderStateMixin {
  final picture = ValueNotifier(const HandsPicture());
  SemanticsHandle? _semantics;
  late final Ticker _ticker = createTicker(_tick);
  Duration _now = Duration.zero;

  StudioOptions get _options => widget.options.value;
  bool get _dwells => _options.dwell != DwellTime.off;
  bool get _scans => _options.switches != SwitchMode.off;

  @override
  void initState() {
    super.initState();
    widget.options.addListener(_optionsChanged);
    FocusManager.instance.addEarlyKeyEventHandler(_key);
    _optionsChanged();
  }

  @override
  void didUpdateWidget(HandsFree oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.options == widget.options) return;
    oldWidget.options.removeListener(_optionsChanged);
    widget.options.addListener(_optionsChanged);
    _optionsChanged();
  }

  @override
  void dispose() {
    widget.options.removeListener(_optionsChanged);
    FocusManager.instance.removeEarlyKeyEventHandler(_key);
    _restart();
    _ticker.dispose();
    _semantics?.dispose();
    picture.dispose();
    super.dispose();
  }

  void _optionsChanged() {
    final wanted = _dwells || _scans;
    if (wanted && _semantics == null) {
      _semantics = SemanticsBinding.instance.ensureSemantics();
    } else if (!wanted) {
      _semantics?.dispose();
      _semantics = null;
    }
    if (!_dwells) _forgetRest();
    _restart();
    if (_scans) _settle();
    _show();
  }

  void _startClock() {
    if (!_ticker.isActive) {
      _now = Duration.zero;
      _restSince = Duration.zero;
      _ticker.start();
    }
  }

  /// The clock of this widget stops when nothing waits for it: an
  /// application where nothing moves does no work.
  void _stopClockIfIdle() {
    if (_restsAt == null && _leading == null && _ticker.isActive) {
      _ticker.stop();
    }
  }

  RenderView get _view => RendererBinding.instance.renderViews.firstWhere(
    (view) => view.flutterView == View.of(context),
  );

  void _tick(Duration elapsed) {
    final since = elapsed - _now;
    _now = elapsed;
    _tickRest();
    _tickLead(since);
    _stopClockIfIdle();
  }

  // --- A pointer at rest ------------------------------------------------------

  /// How far a pointer may tremble and still be at rest.
  static const restReach = 18.0;

  /// The ring appears once the pointer has clearly stopped.
  static const _before = Duration(milliseconds: 200);

  PointerHoverEvent? _hover;
  Offset? _restsAt;
  Duration _restSince = Duration.zero;

  /// Where the pointer has just clicked: it clicks again only once it has
  /// left that place.
  Offset? _clickedAt;
  static int _pointers = 0x48414e44;

  void _forgetRest() {
    _restsAt = null;
    _hover = null;
    _clickedAt = null;
  }

  void _moved(PointerHoverEvent event) {
    if (!_dwells) return;
    _hover = event;
    final clicked = _clickedAt;
    if (clicked != null) {
      if ((event.position - clicked).distance <= restReach * 1.5) return;
      _clickedAt = null;
    }
    final at = _restsAt;
    if (at != null && (event.position - at).distance <= restReach) return;
    _restsAt = event.position;
    _startClock();
    _restSince = _now;
    _show();
  }

  /// A press of the person's own: the pointer waits until it moves away.
  void _pressed(PointerDownEvent event) {
    if (!_dwells || event.pointer >= 0x48414e44) return;
    _restsAt = null;
    _clickedAt = event.position;
    _show();
  }

  void _tickRest() {
    final at = _restsAt;
    final wait = _options.dwell.rest;
    if (at == null || wait == null) return;
    final rested = _now - _restSince;
    if (rested < _before) return;
    if (rested < wait) {
      // Whether something is there is looked for as the ring appears, and
      // again at the end: a dialog may have come between.
      if (picture.value.restsAt == null && !_answers(at)) {
        _restsAt = null;
      }
      _show();
      return;
    }
    _restsAt = null;
    _clickedAt = _hover?.position ?? at;
    _show();
    if (_answers(at)) _click(at);
  }

  bool _answers(Offset at) => _onSheet(at) || _targetAt(at) != null;

  HandTarget? _targetAt(Offset at) {
    HandTarget? smallest;
    for (final target in handTargets(_view)) {
      if (!target.rect.contains(at)) continue;
      if (smallest == null ||
          target.rect.width * target.rect.height <=
              smallest.rect.width * smallest.rect.height) {
        smallest = target;
      }
    }
    return smallest;
  }

  /// Whether [at] is on the sheet, with nothing above it.
  bool _onSheet(Offset at) {
    final pilot = sheetPilot;
    final surface = pilot?.surface;
    if (pilot == null || surface == null) return false;
    if (!(pilot.sheet?.contains(at) ?? false) && !pilot.carries) return false;
    final hit = HitTestResult();
    GestureBinding.instance.hitTestInView(hit, at, View.of(context).viewId);
    return hit.path.any((entry) => identical(entry.target, surface));
  }

  void _click(Offset at) {
    final target = _onSheet(at) ? null : _targetAt(at);
    if (target != null &&
        (target.action == SemanticsAction.tap ||
            target.action == SemanticsAction.longPress)) {
      _perform(target);
      return;
    }
    final viewId = View.of(context).viewId;
    final pointer = ++_pointers;
    final device = _hover?.device ?? 0;
    final time = _hover?.timeStamp ?? Duration.zero;
    final binding = GestureBinding.instance;
    binding
      ..handlePointerEvent(
        PointerDownEvent(
          viewId: viewId,
          pointer: pointer,
          device: device,
          kind: PointerDeviceKind.mouse,
          position: at,
          buttons: kPrimaryButton,
          timeStamp: time,
        ),
      )
      ..handlePointerEvent(
        PointerUpEvent(
          viewId: viewId,
          pointer: pointer,
          device: device,
          kind: PointerDeviceKind.mouse,
          position: at,
          timeStamp: time,
        ),
      );
  }

  void _perform(HandTarget target) =>
      _view.owner?.semanticsOwner?.performAction(target.node, target.action);

  // --- One or two switches ------------------------------------------------------

  /// The groups between which the light goes; null for the sheet.
  List<List<HandTarget>?> _groups = const [];
  int _group = 0;

  /// The group that was chosen, and the light inside it.
  List<HandTarget>? _inside;
  int _item = 0;
  int _rounds = 0;

  /// The rose of the winds, when the sheet was chosen.
  RoseStep? _rose;
  RoseStep? _leading;

  /// With one switch, the time that the light stays where it is.
  Timer? _step;
  Timer? _afterPress;
  List<HandTarget> _beforePress = const [];

  void _restart() {
    _step?.cancel();
    _afterPress?.cancel();
    _afterPress = null;
    _inside = null;
    _rose = null;
    _leading = null;
    _group = 0;
    _item = 0;
    _rounds = 0;
    _groups = const [];
  }

  bool get _sheetInReach {
    final pilot = sheetPilot;
    final sheet = pilot?.sheet;
    if (pilot == null || sheet == null) return false;
    // A dialog stands above the middle of the sheet, a panel does not.
    return [
          sheet.center,
          sheet.topLeft + const Offset(20, 20),
          sheet.bottomRight - const Offset(20, 20),
        ].where(_onSheet).length >=
        2;
  }

  /// The groups as they are now. What a press has just brought, a panel or
  /// a dialog, comes first; then, in the studio, the sheet and the buttons
  /// under it, which serve the most.
  void _look() {
    final targets = handTargets(_view);
    final sheet = _sheetInReach;
    final clusters = handClusters(targets);
    if (sheet) {
      // The lowest first, each from left to right.
      double top(List<List<HandTarget>> cluster) => cluster
          .expand((group) => group)
          .map((target) => target.rect.top)
          .reduce(math.min);
      double left(List<List<HandTarget>> cluster) => cluster
          .expand((group) => group)
          .map((target) => target.rect.left)
          .reduce(math.min);
      clusters.sort((a, b) {
        final lower = top(b) - top(a);
        return lower.abs() > 24
            ? lower.sign.toInt()
            : left(a).compareTo(left(b));
      });
    }
    final groups = [for (final cluster in clusters) ...cluster];
    // A panel brings several buttons at once; a tool that has just been
    // chosen only moves its neighbours, or names another size.
    final known = {for (final target in _beforePress) target.label};
    final brought = known.isEmpty
        ? const <String>{}
        : {
            for (final target in targets)
              if (!known.contains(target.label)) target.label,
          };
    bool isNew(List<HandTarget> group) =>
        brought.length >= 3 &&
        group.every((target) => brought.contains(target.label));
    final fresh = [
      for (final group in groups)
        if (isNew(group)) group,
    ];
    final others = [
      for (final group in groups)
        if (!isNew(group)) group,
    ];
    _groups = [...fresh, if (sheet) null, ...others];
    if (_group >= _groups.length) _group = 0;
  }

  void _lightUp() {
    _step?.cancel();
    if (_options.switches == SwitchMode.one && _leading == null) {
      _step = Timer(_options.switchPace.step, _next);
    }
    _show();
  }

  void _tickLead(Duration since) {
    final leading = _leading;
    if (leading == null) return;
    final seconds = since.inMicroseconds / Duration.microsecondsPerSecond;
    sheetPilot?.lead(leading.way! * (_options.switchPace.speed * seconds));
    _show();
  }

  /// The light goes on.
  void _next() {
    if (!mounted || _afterPress != null) return;
    final rose = _rose;
    if (rose != null) {
      _rose = RoseStep.values[(rose.index + 1) % RoseStep.values.length];
    } else if (_inside case final inside?) {
      _item++;
      if (_item >= inside.length) {
        _item = 0;
        _rounds++;
        // Nothing wanted there: back to the groups, at once with two
        // switches, after two rounds when the light goes by itself.
        if (_options.switches == SwitchMode.two || _rounds >= 2) {
          _inside = null;
          _look();
        }
      }
    } else {
      _look();
      _group = _groups.isEmpty ? 0 : (_group + 1) % _groups.length;
    }
    _lightUp();
  }

  void _choose() {
    final pilot = sheetPilot;
    if (_leading != null) {
      _leading = null;
      _stopClockIfIdle();
      _lightUp();
      return;
    }
    final rose = _rose;
    if (rose != null && pilot != null) {
      switch (rose) {
        case RoseStep.press:
          pilot.press();
          // A stamp, a text: pressed and lifted at once.
          if (!pilot.draws && pilot.down) pilot.press();
          _settle();
          _rose = pilot.draws ? RoseStep.north : RoseStep.press;
        case RoseStep.leave:
          if (pilot.down) pilot.press();
          _rose = null;
          _look();
          _group = _groups.length > 1 ? 1 : 0;
        case _:
          _leading = rose;
          _startClock();
      }
      if (_afterPress == null) _lightUp();
      return;
    }
    if (_groups.isEmpty) {
      _look();
      _lightUp();
      return;
    }
    final inside = _inside;
    if (inside == null) {
      final group = _groups[_group];
      if (group == null) {
        _rose = RoseStep.press;
      } else if (group.length == 1) {
        _activate(group.single);
      } else {
        _inside = group;
        _item = 0;
        _rounds = 0;
      }
      _lightUp();
      return;
    }
    _activate(inside[_item]);
  }

  void _activate(HandTarget target) {
    _beforePress = handTargets(_view);
    // The node may have been made again since the light came: the one that
    // stands there now is pressed.
    for (final now in _beforePress) {
      if (now.sameAs(target)) {
        _perform(now);
        break;
      }
    }
    _settle();
  }

  /// Leaves a dialog or a panel the time to come before the light starts
  /// again, from what the press has brought.
  void _settle() {
    _inside = null;
    _rounds = 0;
    _step?.cancel();
    _afterPress?.cancel();
    _afterPress = Timer(const Duration(milliseconds: 420), () {
      _afterPress = null;
      if (!mounted || !_scans) return;
      if (_rose != null && _sheetInReach) {
        _lightUp();
        return;
      }
      _rose = null;
      _group = 0;
      _look();
      _beforePress = const [];
      _lightUp();
    });
    _show();
  }

  static final _nextKeys = {
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.gameButtonB,
  };
  static final _chooseKeys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.gameButtonA,
  };

  KeyEventResult _key(KeyEvent event) {
    if (!_scans) return KeyEventResult.ignored;
    final next = _nextKeys.contains(event.logicalKey);
    final choose = _chooseKeys.contains(event.logicalKey);
    if (!next && !choose) return KeyEventResult.ignored;
    if (event is KeyDownEvent && _afterPress == null) {
      if (next && _options.switches == SwitchMode.two && _leading == null) {
        if (_groups.isEmpty) {
          _look();
          _lightUp();
        } else {
          _next();
        }
      } else {
        _choose();
      }
    }
    return KeyEventResult.handled;
  }

  // --- What is seen ---------------------------------------------------------------

  void _show() {
    if (!mounted) return;
    final wait = _options.dwell.rest;
    final at = _restsAt;
    final rested = at == null || wait == null || _now - _restSince < _before
        ? 0.0
        : ((_now - _restSince).inMicroseconds / wait.inMicroseconds).clamp(
            0.0,
            1.0,
          );
    Rect? lit;
    var name = '';
    final pilot = sheetPilot;
    if (_scans && _afterPress == null && _groups.isNotEmpty && _rose == null) {
      final inside = _inside;
      final group = _groups[_group.clamp(0, _groups.length - 1)];
      if (inside != null) {
        final target = inside[_item.clamp(0, inside.length - 1)];
        lit = target.rect;
        name = target.label;
      } else if (group == null) {
        lit = pilot?.sheet;
        name = tr('La feuille');
      } else {
        lit = group
            .map((target) => target.rect)
            .reduce((a, b) => a.expandToInclude(b));
        if (group.length == 1) name = group.single.label;
      }
    }
    if (name.isNotEmpty && name != picture.value.name) {
      widget.onName?.call(name);
    }
    picture.value = HandsPicture(
      restsAt: rested > 0 ? (_hover?.position ?? at) : null,
      rested: rested,
      lit: lit,
      inGroup: _inside != null,
      name: name,
      rose: _scans ? _rose : null,
      roseAt: _rose == null ? null : pilot?.at,
      leading: _leading != null,
      toolDown: pilot?.down ?? false,
    );
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerHover: _moved,
    onPointerDown: _pressed,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: const Key('handsFree'),
                  painter: HandsPainter(picture),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The ring of a pointer at rest, the light of the switches, the rose of
/// the winds: each with a white line around its colour, to be seen on any
/// drawing and any universe.
class HandsPainter extends CustomPainter {
  HandsPainter(this.picture) : super(repaint: picture);
  final ValueNotifier<HandsPicture> picture;

  static const _white = Color(0xffffffff);

  /// Where the places of the rose stand around the tool.
  static Offset roseOffset(RoseStep step) => switch (step) {
    RoseStep.press => Offset.zero,
    RoseStep.leave => const Offset(0, 124),
    _ => step.way! * 74,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final shown = picture.value;
    if (shown.restsAt case final at?) _paintRest(canvas, at, shown.rested);
    if (shown.lit case final lit?) {
      _paintLight(canvas, size, lit, shown);
    }
    if (shown.rose case final rose?) {
      if (shown.roseAt case final at?) {
        _paintRose(canvas, size, at, rose, shown);
      }
    }
  }

  void _paintRest(Canvas canvas, Offset at, double rested) {
    final ring = Rect.fromCircle(center: at, radius: 24);
    canvas
      ..drawCircle(
        at,
        24,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..color = _white.withValues(alpha: .85),
      )
      ..drawArc(
        ring,
        -math.pi / 2,
        2 * math.pi * rested,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5.5
          ..color = studioGreen,
      );
  }

  void _paintLight(Canvas canvas, Size size, Rect lit, HandsPicture shown) {
    final around = RRect.fromRectAndRadius(
      lit
          .inflate(shown.inGroup ? 4 : 8)
          .intersect((Offset.zero & size).deflate(3)),
      const Radius.circular(18),
    );
    canvas
      ..drawRRect(
        around,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = _white.withValues(alpha: .9),
      )
      ..drawRRect(
        around,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5
          ..color = studioGreen,
      );
    if (shown.name.isNotEmpty) {
      _paintName(canvas, size, around.outerRect, shown.name);
    }
  }

  /// The name of what is lit, above it, or under it at the top of the
  /// screen.
  void _paintName(Canvas canvas, Size size, Rect around, String name) {
    final text = TextPainter(
      text: TextSpan(
        text: name,
        style: TextStyle(
          fontFamily: 'ColorAtkinson',
          fontFamilyFallback: languagePack.fonts,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: _white,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(60, math.min(360, size.width - 40)));
    final width = text.width + 24;
    final height = text.height + 12;
    final above = around.top - height - 8;
    final top = above >= 4
        ? above
        : math.min(around.bottom + 8, size.height - height - 4);
    final left = (around.center.dx - width / 2)
        .clamp(4.0, math.max(4.0, size.width - width - 4))
        .toDouble();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, width, height),
        const Radius.circular(12),
      ),
      Paint()..color = studioInk,
    );
    text.paint(canvas, Offset(left + 12, top + 6));
    text.dispose();
  }

  void _paintRose(
    Canvas canvas,
    Size size,
    Offset at,
    RoseStep lit,
    HandsPicture shown,
  ) {
    if (shown.leading) {
      // The tool goes: only its way is shown, so as to see the drawing.
      _paintArrow(canvas, at + lit.way! * 40, lit.way!, true);
      return;
    }
    // « Fini » goes above the tool where there is no room under it.
    final low = at.dy + 124 + 26 > size.height;
    for (final step in RoseStep.values) {
      final offset = roseOffset(step);
      final place = at + (step == RoseStep.leave && low ? -offset : offset);
      switch (step) {
        case RoseStep.press:
          _paintDisc(canvas, place, 19, step == lit);
          canvas.drawCircle(
            place,
            shown.toolDown ? 9 : 6,
            Paint()
              ..style = shown.toolDown
                  ? PaintingStyle.fill
                  : PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = step == lit ? _white : studioInk,
          );
        case RoseStep.leave:
          _paintDisc(canvas, place, 22, step == lit);
          final ink = Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 4
            ..color = step == lit ? _white : studioInk;
          canvas.drawPath(
            Path()
              ..moveTo(place.dx - 9, place.dy + 1)
              ..lineTo(place.dx - 2, place.dy + 8)
              ..lineTo(place.dx + 10, place.dy - 7),
            ink,
          );
        case _:
          _paintArrow(canvas, place, step.way!, step == lit);
      }
    }
  }

  void _paintDisc(Canvas canvas, Offset at, double radius, bool lit) {
    canvas
      ..drawCircle(at, radius + 2.5, Paint()..color = _white)
      ..drawCircle(
        at,
        radius,
        Paint()..color = lit ? studioGreen : const Color(0xfff1eef8),
      )
      ..drawCircle(
        at,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = studioInk.withValues(alpha: lit ? 1 : .35),
      );
  }

  void _paintArrow(Canvas canvas, Offset at, Offset way, bool lit) {
    _paintDisc(canvas, at, lit ? 23 : 19, lit);
    final side = Offset(-way.dy, way.dx);
    canvas.drawPath(
      Path()..addPolygon([
        at + way * 11,
        at - way * 7 + side * 9,
        at - way * 3,
        at - way * 7 - side * 9,
      ], true),
      Paint()..color = lit ? _white : studioInk,
    );
  }

  @override
  bool shouldRepaint(HandsPainter old) => old.picture != picture;
}

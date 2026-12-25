// SPDX-License-Identifier: MIT
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'rust_document.dart' show maxTextBytes, maxTextLines;
import 'fit_to_screen.dart';
import 'inside_menu.dart';
import 'screen_keyboard.dart';
import 'size_choice.dart';
import 'text_layout.dart';
import 'language.dart';
import 'studio_colors.dart';

/// What the child confirmed: normalized characters, a size choice and the
/// font of the letters (one of [textFonts]).
class TextEntry {
  const TextEntry(this.text, this.size, [this.font = 0]);
  final String text;
  final ObjectSize size;
  final int font;
}

/// Says why a text cannot stand on the sheet at a size and in a font, or
/// null when it can.
typedef TextProblem = String? Function(String text, ObjectSize size, int font);

/// Asks for the characters of a new or existing text. Returns null when the
/// dialog is cancelled; the caller's drawing is never touched from here.
///
/// [problem] is asked when the text is confirmed: while it answers, the
/// dialog stays open with that sentence and every typed word. A click beside
/// the dialog does not close it either: only Annuler and Échap give up what
/// was typed.
///
/// [onKeyStruck] is told of each change typed in the text, on a keyboard or
/// on the keys to click: true for a space or a new line, false for anything
/// else — the studio strikes a key of its typewriter.
Future<TextEntry?> showTextEntryDialog(
  BuildContext context, {
  String initialText = '',
  required ObjectSize initialSize,
  int initialFont = 0,
  bool editing = false,
  TextProblem? problem,
  bool screenKeyboard = false,
  ValueChanged<bool>? onKeyStruck,
}) => showDialog<TextEntry>(
  context: context,
  barrierDismissible: false,
  builder: (_) => FitDialog(
    child: TextEntryDialog(
      initialText: initialText,
      initialSize: initialSize,
      initialFont: initialFont,
      editing: editing,
      problem: problem,
      screenKeyboard: screenKeyboard,
      onKeyStruck: onKeyStruck,
    ),
  ),
);

class TextEntryDialog extends StatefulWidget {
  const TextEntryDialog({
    super.key,
    this.initialText = '',
    required this.initialSize,
    this.initialFont = 0,
    this.editing = false,
    this.problem,
    this.screenKeyboard = false,
    this.onKeyStruck,
  });
  final String initialText;
  final ObjectSize initialSize;

  /// The letters of the text; the keys to click keep those chosen before.
  final int initialFont;
  final bool editing;
  final TextProblem? problem;

  /// Keys to click under the field, for who writes with a pointer only.
  final bool screenKeyboard;

  /// Told of each change typed in the text: true for a space or a new line.
  final ValueChanged<bool>? onKeyStruck;

  /// What a child may type in a new text. A text that is already longer,
  /// from a project made elsewhere, is not held to it: it may be changed
  /// and grow up to what a project keeps, and is never cut.
  static const typedCharacters = 280;

  /// With the keys to click, everything must stay in view without scrolling:
  /// who writes with a pointer only may have nothing to scroll with. Letters
  /// enlarged by the system are enlarged in this dialog as far as the height
  /// of the window allows, and no further.
  static double keysTextScaleLimit(Size window) {
    // What the dialog may take of the window, less a margin for letters a
    // little taller than those it was measured with.
    final room = window.height - 2 * _inset - 10;
    var limit = _heights.first.$1;
    for (final (scale, height) in _heights) {
      if (height <= room) limit = scale;
    }
    return limit;
  }

  static const _inset = 16.0;
  // The height the dialog with its keys needs for letters enlarged that many
  // times, measured with the letters of the interface (Atkinson
  // Hyperlegible, step G3 of Color 1.2). From about one and a half the two
  // buttons go under the sizes. A test lays the dialog out in windows of
  // several sizes and fails if these no longer hold.
  static const _heights = [
    (1.0, 456.0),
    (1.25, 480.0),
    (1.5, 560.0),
    (1.75, 582.0),
    (2.0, 606.0),
    (2.5, 660.0),
    (3.0, 730.0),
  ];
  static String get tooManyLines => trf(
    'Ton texte a trop de lignes : il peut en avoir {0} au plus.',
    [maxTextLines],
  );
  static String get tooLong => tr(
    'Ton texte est trop long pour être gardé en entier. Raccourcis-le un peu.',
  );

  @override
  State<TextEntryDialog> createState() => _TextEntryDialogState();
}

class _TextEntryDialogState extends State<TextEntryDialog> {
  late final _controller = TextEditingController(text: widget.initialText);
  late ObjectSize _size = widget.initialSize;
  late int _font = widget.initialFont.clamp(0, textFonts.length - 1);

  /// Why the last confirmation was not accepted; cleared by the next change.
  String? _problem;

  // The text as the last change left it, to tell a typed change from a move
  // of the cursor.
  late String _typed = widget.initialText;

  String? get _text => normalizeTextInput(_controller.text);

  // A text that came longer than a child types is not stopped at that
  // length. No character holds less than one byte: one more of them than a
  // project keeps bytes is already too long, and confirming says so. The
  // field takes that one and no more, so that a text pasted far too long is
  // announced, not cut to the limit without a word.
  late final _limit =
      widget.initialText.characters.length > TextEntryDialog.typedCharacters
      ? maxTextBytes + 1
      : TextEntryDialog.typedCharacters;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_heardTyping);
  }

  @override
  void dispose() {
    _controller.removeListener(_heardTyping);
    _controller.dispose();
    super.dispose();
  }

  // One key for each change of the characters: the space bar for a space or
  // a new line just typed, a letter for anything else, a character taken
  // back included. A move of the cursor changes nothing, and is not heard.
  void _heardTyping() {
    final text = _controller.text;
    if (text == _typed) return;
    final before = _typed;
    _typed = text;
    final struck = widget.onKeyStruck;
    if (struck == null) return;
    final caret = _controller.selection.baseOffset;
    final grew = text.length > before.length;
    final typed = grew && caret > 0 && caret <= text.length
        ? text.substring(caret - 1, caret)
        : '';
    struck(typed == ' ' || typed == '\n');
  }

  void _confirm() {
    final text = _text;
    if (text == null) return;
    // Nothing is dropped without a word: the end of a text that is too
    // long would otherwise be cut by the normalization.
    final problem = switch (textExcess(_controller.text)) {
      TextExcess.lines => TextEntryDialog.tooManyLines,
      TextExcess.length => TextEntryDialog.tooLong,
      null => widget.problem?.call(text, _size, _font),
    };
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.pop(context, TextEntry(text, _size, _font));
  }

  @override
  Widget build(BuildContext context) {
    final dialog = _dialog(context);
    if (!widget.screenKeyboard) return dialog;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: TextEntryDialog.keysTextScaleLimit(
        MediaQuery.sizeOf(context),
      ),
      child: dialog,
    );
  }

  Widget _dialog(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.enter, meta: true): _confirm,
      const SingleActivator(LogicalKeyboardKey.enter, control: true): _confirm,
      // The barrier does not close this dialog; Échap still gives up.
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          Navigator.pop(context),
    },
    child: AlertDialog(
      key: const Key('textDialog'),
      scrollable: true,
      insetPadding: const EdgeInsets.all(TextEntryDialog._inset),
      // With the keys the dialog is as low as it can be: the letters of
      // the pebbles are a little taller than those of a system, and all of
      // it must still be in view in the smallest window.
      titlePadding: widget.screenKeyboard
          ? const EdgeInsets.fromLTRB(24, 16, 24, 0)
          : null,
      contentPadding: widget.screenKeyboard
          ? const EdgeInsets.fromLTRB(24, 12, 24, 8)
          : null,
      title: Text(
        widget.editing ? tr('Change ton texte') : tr('Écris ton texte'),
      ),
      content: SizedBox(
        width: widget.screenKeyboard ? ScreenKeyboard.width + 8 : 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('textField'),
              controller: _controller,
              autofocus: true,
              minLines: 2,
              // With the keys the field keeps its height, and a longer text
              // scrolls inside: a key must not slide from under the pointer
              // because a line was added.
              maxLines: widget.screenKeyboard ? 2 : 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(_limit)],
              // Never the menu of the system, which leads to the web and
              // to other applications: only what stays in Color.
              contextMenuBuilder: insideContextMenu,
              // A sign that the letters of the interface do not have is
              // shown in those of the sheet, where it will be drawn.
              // In the letters chosen, as the sheet will show them.
              style: TextStyle(
                fontSize: 20,
                fontFamily: _font == 0 ? null : textFonts[_font].family,
                fontFamilyFallback: [
                  colorTextFontFamily,
                  ...languagePack.fonts,
                ],
              ),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: tr('Ton texte'),
                hintText: tr('Écris ici…'),
                helperText: tr('La touche Entrée passe à la ligne.'),
                helperMaxLines: 3,
                errorText: _problem,
                errorMaxLines: 4,
              ),
              onChanged: (_) => setState(() => _problem = null),
            ),
            if (widget.screenKeyboard) ...[
              const SizedBox(height: 10),
              Center(
                child: ScreenKeyboard(
                  controller: _controller,
                  limit: _limit,
                  onChanged: () => setState(() => _problem = null),
                ),
              ),
            ],
            if (!widget.screenKeyboard) ...[
              const SizedBox(height: 16),
              _fontChoice(),
              const SizedBox(height: 12),
              _sizeChoice(),
            ],
          ],
        ),
      ),
      actionsPadding: widget.screenKeyboard
          ? const EdgeInsets.fromLTRB(16, 4, 16, 12)
          : const EdgeInsets.all(16),
      actionsOverflowButtonSpacing: 8,
      // With the keys, the sizes stand beside the two buttons: the field,
      // the keys and the buttons are then all in view in the smallest
      // window, for who cannot scroll.
      actionsAlignment: widget.screenKeyboard
          ? MainAxisAlignment.spaceBetween
          : null,
      actions: widget.screenKeyboard
          ? [
              _sizeChoice(label: tr('Taille')),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _cancelButton(),
                  const SizedBox(width: 8),
                  _confirmButton(),
                ],
              ),
            ]
          : [_cancelButton(), _confirmButton()],
    ),
  );

  // The five fonts of a text, each written in itself.
  Widget _fontChoice() => Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(tr('Lettres')),
      for (final (index, face) in textFonts.indexed)
        Tooltip(
          message: tr(face.name),
          excludeFromSemantics: true,
          child: OutlinedButton(
            key: Key('textFont-$index'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(56, 48),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              backgroundColor: index == _font ? _chosen : null,
              side: BorderSide(
                color: index == _font ? _chosenLine : _line,
                width: index == _font ? 2 : 1,
              ),
            ),
            onPressed: () => setState(() {
              _font = index;
              _problem = null;
            }),
            // Its name and its state on the button, which a screen reader
            // can press.
            child: Semantics(
              selected: index == _font,
              label: trf('Lettres {0}', [tr(face.name)]),
              child: ExcludeSemantics(
                child: Text(
                  tr('Abc'),
                  style: TextStyle(
                    fontFamily: face.family,
                    fontSize: index == 4 ? 15 : 18,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  // A chosen face in the colour of a choice of the look, with a line of
  // its accent around it.
  static Color get _chosen => studioSelected;
  static Color get _chosenLine => studioGreen;
  static Color get _line => studioQuietMark;

  Widget _sizeChoice({String? label}) => Wrap(
    spacing: 12,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(label ?? tr('Taille des lettres')),
      SizeChoiceControl(
        keyPrefix: 'textDialogSize',
        value: _size,
        what: tr('du texte'),
        onChanged: (size) => setState(() {
          _size = size;
          _problem = null;
        }),
      ),
    ],
  );

  Widget _cancelButton() => TextButton(
    key: const Key('cancelText'),
    style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
    onPressed: () => Navigator.pop(context),
    child: Text(tr('Annuler')),
  );

  Widget _confirmButton() => FilledButton(
    key: const Key('confirmText'),
    style: FilledButton.styleFrom(minimumSize: const Size(88, 48)),
    onPressed: _text == null ? null : _confirm,
    child: Text(widget.editing ? tr('Changer le texte') : tr('Poser le texte')),
  );
}

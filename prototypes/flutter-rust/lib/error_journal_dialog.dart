// SPDX-License-Identifier: MIT
// « Journal des erreurs », in the options: what the journal holds, for the
// adult who asks for help. It is read and copied here; Color sends nothing.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'error_journal.dart';
import 'fit_to_screen.dart';
import 'inside_menu.dart';
import 'language.dart';

/// [journal]: that of the running application unless a test gives its own.
Future<void> showErrorJournal(BuildContext context, {ErrorJournal? journal}) =>
    showDialog<void>(
      context: context,
      builder: (_) => FitDialog(
        child: ErrorJournalDialog(journal: journal ?? errorJournal),
      ),
    );

class ErrorJournalDialog extends StatefulWidget {
  const ErrorJournalDialog({super.key, required this.journal});
  final ErrorJournal journal;

  @override
  State<ErrorJournalDialog> createState() => _ErrorJournalDialogState();
}

class _ErrorJournalDialogState extends State<ErrorJournalDialog> {
  final _close = FocusNode(debugLabel: 'closeErrorJournal');

  // What is read does not change under the eyes: an error that comes while
  // the dialog is open is seen the next time.
  late String _text = widget.journal.text;
  bool _copied = false;

  @override
  void dispose() {
    _close.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _text));
    } on PlatformException {
      // The text can still be selected.
      return;
    }
    if (mounted) setState(() => _copied = true);
  }

  Future<void> _erase() async {
    // The button that was pressed goes away with the errors.
    _close.requestFocus();
    setState(() => _text = '');
    await widget.journal.clear();
  }

  @override
  Widget build(BuildContext context) {
    final empty = _text.isEmpty;
    final button = TextButton.styleFrom(minimumSize: const Size(48, 48));
    return AlertDialog(
      key: const Key('errorJournalDialog'),
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(tr('Journal des erreurs')),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr(
                'Quand quelque chose ne marche pas, Color le note ici, sans '
                'le nom ni le contenu des dessins. Rien n’est envoyé : on '
                'peut copier ce journal pour demander de l’aide.',
              ),
            ),
            const SizedBox(height: 16),
            if (empty)
              Text(
                tr('Aucune erreur pour le moment.'),
                key: const Key('errorJournalEmpty'),
              )
            else
              SelectableText(
                _text,
                key: const Key('errorJournalText'),
                style: const TextStyle(fontSize: 13, height: 1.35),
                contextMenuBuilder: insideContextMenu,
              ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(16),
      actionsOverflowButtonSpacing: 4,
      actions: [
        if (!empty) ...[
          TextButton(
            key: const Key('eraseErrorJournal'),
            style: button,
            onPressed: _erase,
            child: Text(tr('Effacer')),
          ),
          TextButton(
            key: const Key('copyErrorJournal'),
            style: button,
            onPressed: _copy,
            // Said again by a screen reader once it is done.
            child: Semantics(
              liveRegion: _copied,
              child: Text(_copied ? tr('C’est copié.') : tr('Tout copier')),
            ),
          ),
        ],
        FilledButton(
          key: const Key('closeErrorJournal'),
          focusNode: _close,
          autofocus: true,
          style: FilledButton.styleFrom(minimumSize: const Size(88, 48)),
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Fermer')),
        ),
      ],
    );
  }
}

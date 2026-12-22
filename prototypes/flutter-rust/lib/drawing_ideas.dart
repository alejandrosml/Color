// SPDX-License-Identifier: MIT
// « Une idée ? » (Color 1.5): for a child before a white sheet, something to
// draw, drawn by lot: who, with what, and sometimes when. Said in words and
// in pictures, those of the stamps, so that a child who does not read yet
// understands it too. An idea is never a task: any other one is as good, and
// nothing looks at what is drawn.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'fit_to_screen.dart';
import 'galets.dart';
import 'language.dart';
import 'stamp_catalog.dart';
import 'stamp_dialog.dart';
import 'studio_colors.dart';
import 'voice.dart';

/// A few words and the stamp that shows them.
@immutable
class IdeaPart {
  const IdeaPart(this.french, this.stamp);
  final String french;
  final int stamp;
  String get label => tr(french);
}

/// Who, or what, is drawn.
const ideaSubjects = [
  IdeaPart('Un chat', 8),
  IdeaPart('Un chien', 22),
  IdeaPart('Un oiseau', 21),
  IdeaPart('Un poisson', 9),
  IdeaPart('Un papillon', 10),
  IdeaPart('Un arbre', 6),
  IdeaPart('Un champignon', 18),
  IdeaPart('Un bateau', 13),
  IdeaPart('Une fleur', 5),
  IdeaPart('Une maison', 7),
  IdeaPart('Une voiture', 12),
  IdeaPart('Une fusée', 14),
];

/// With what, or where. Each goes with every subject, in both languages.
const ideaTwists = [
  IdeaPart('avec une couronne', 19),
  IdeaPart('avec un grand sourire', 16),
  IdeaPart('avec un ballon', 11),
  IdeaPart('avec une pomme', 15),
  IdeaPart('avec plein de cœurs', 1),
  IdeaPart('sur un nuage', 4),
  IdeaPart('sur la Lune', 3),
  IdeaPart('sous un arc-en-ciel', 23),
  IdeaPart('sous un champignon', 18),
  IdeaPart('dans un bateau', 13),
  IdeaPart('au milieu des fleurs', 5),
  IdeaPart('à côté d’une maison', 7),
  IdeaPart('avec un ami papillon', 10),
];

/// When: one idea out of two has it.
const ideaMoments = [
  IdeaPart('sous la pluie', 20),
  IdeaPart('au soleil', 2),
  IdeaPart('sous les étoiles', 0),
  IdeaPart('un jour d’orage', 17),
];

@immutable
class DrawingIdea {
  const DrawingIdea(this.parts);

  /// Draws an idea by lot, another one than [than]. No picture comes twice.
  factory DrawingIdea.drawn(math.Random random, {DrawingIdea? than}) {
    IdeaPart one(List<IdeaPart> among, List<IdeaPart> already) {
      final free = [
        for (final part in among)
          if (already.every((other) => other.stamp != part.stamp)) part,
      ];
      return free[random.nextInt(free.length)];
    }

    final subject = one(ideaSubjects, [?than?.parts.first]);
    final twist = one(ideaTwists, [subject, ?than?.parts[1]]);
    return DrawingIdea([
      subject,
      twist,
      if (random.nextBool()) one(ideaMoments, [subject, twist]),
    ]);
  }

  final List<IdeaPart> parts;

  /// « Un chat avec une couronne, sous la pluie. »
  String get sentence => parts.length > 2
      ? trf('{0} {1}, {2}.', [for (final part in parts) part.label])
      : trf('{0} {1}.', [for (final part in parts) part.label]);
}

/// Shows an idea, and others as long as the child asks; the one the child
/// keeps, or null when the dialog is left.
Future<DrawingIdea?> showIdeaDialog(
  BuildContext context, {
  required math.Random random,
  DrawingIdea? first,
}) => showDialog<DrawingIdea>(
  context: context,
  builder: (_) => FitDialog(
    child: _IdeaDialog(random: random, first: first),
  ),
);

class _IdeaDialog extends StatefulWidget {
  const _IdeaDialog({required this.random, this.first});
  final math.Random random;
  final DrawingIdea? first;

  @override
  State<_IdeaDialog> createState() => _IdeaDialogState();
}

class _IdeaDialogState extends State<_IdeaDialog> {
  late DrawingIdea _idea = widget.first ?? DrawingIdea.drawn(widget.random);

  // The colour a stamp wears when it takes the one in hand: each its own,
  // whatever the child was drawing with.
  static const _tints = {4: 0x8fb8dc, 1: 0xe63946, 5: 0xef7fa8};

  @override
  Widget build(BuildContext context) {
    StampCatalog? catalog;
    try {
      catalog = StampCatalog.instance;
    } catch (_) {
      // The words are enough without the core's pictures.
    }
    return AlertDialog(
      key: const Key('ideaDialog'),
      scrollable: true,
      title: Text(tr('Une idée ?')),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (catalog != null)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 10,
                children: [
                  for (final part in _idea.parts)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: studioSelected,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: StampPreview(
                          stamp: catalog.stamps.firstWhere(
                            (stamp) => stamp.id == part.stamp,
                          ),
                          rgb: _tints[part.stamp] ?? 0x4f7fd0,
                          size: 96,
                        ),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 18),
            Semantics(
              liveRegion: true,
              child: Spoken(
                text: _idea.sentence,
                child: Text(
                  _idea.sentence,
                  key: const Key('ideaSentence'),
                  textAlign: TextAlign.center,
                  style: galetText(22, bold: true),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr('Ou tout autre chose : c’est toi qui dessines.'),
              textAlign: TextAlign.center,
              style: galetText(15, color: studioCaption),
            ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        OutlinedButton.icon(
          key: const Key('anotherIdea'),
          onPressed: () => setState(
            () => _idea = DrawingIdea.drawn(widget.random, than: _idea),
          ),
          icon: const Icon(Icons.casino_outlined),
          label: Text(tr('Une autre')),
        ),
        FilledButton.icon(
          key: const Key('keepIdea'),
          onPressed: () => Navigator.pop(context, _idea),
          icon: const Icon(Icons.brush),
          label: Text(tr('Je dessine !')),
        ),
      ],
    );
  }
}

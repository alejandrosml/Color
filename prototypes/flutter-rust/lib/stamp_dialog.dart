// SPDX-License-Identifier: MIT
import 'package:material_ui/material_ui.dart';

import 'child_art.dart';
import 'fit_to_screen.dart';
import 'own_stamps.dart';
import 'stamp_catalog.dart';
import 'studio_colors.dart';
import 'language.dart';
import 'galets.dart';
import 'studio_theme.dart';

/// A catalogue stamp drawn at any size, tinted with the current colour.
class StampPreview extends StatelessWidget {
  const StampPreview({
    super.key,
    required this.stamp,
    required this.rgb,
    this.size = 56,
  });
  final StampArt stamp;
  final int rgb;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _StampPainter(stamp, rgb)),
      ),
    ),
  );
}

class _StampPainter extends CustomPainter {
  const _StampPainter(this.stamp, this.rgb);
  final StampArt stamp;
  final int rgb;

  @override
  void paint(Canvas canvas, Size size) =>
      stamp.paint(canvas, Offset.zero & size, rgb);

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.stamp.id != stamp.id || old.rgb != rgb;
}

/// The themes of the stamps (Color 1.5), one button each: a stamp of it. The
/// name of the one shown is written under them.
class StampThemeBar extends StatelessWidget {
  const StampThemeBar({
    super.key,
    required this.catalog,
    required this.shown,
    required this.rgb,
    required this.onChanged,
    this.own,
  });
  final StampCatalog catalog;

  /// Those of the child, on the button of « Mes tampons ».
  final OwnStamps? own;
  final StampTheme shown;
  final int rgb;
  final ValueChanged<StampTheme>? onChanged;

  StampArt? _cover(StampTheme theme) => theme == StampTheme.mine
      ? theme.of(catalog, own).firstOrNull
      : catalog.stamps.firstWhere((stamp) => stamp.key == theme.cover);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final theme in StampTheme.values)
            GaletButton(
              key: Key('stampTheme-${theme.name}'),
              label: theme.label,
              selected: theme == shown,
              framed: true,
              width: 52,
              height: 52,
              onPressed: onChanged == null ? null : () => onChanged!(theme),
              child: switch (_cover(theme)) {
                final stamp? => galetOnDisc(
                  StampPreview(stamp: stamp, rgb: rgb, size: 36),
                  spread: 2,
                ),
                // Of the child, who has made none yet.
                null => const GaletPicture(art: EduArt.toStamp, size: 40),
              },
            ),
        ],
      ),
      const SizedBox(height: 8),
      // Said by the button itself.
      ExcludeSemantics(
        child: Text(shown.label, style: galetText(15, bold: true)),
      ),
      const SizedBox(height: 6),
    ],
  );
}

/// What [showStampDialog] returns for « Nouveau tampon » and « Retirer ».
const makeOwnStamp = -1, removeOwnStamp = -2;

/// Returns the chosen catalogue identifier, or null when cancelled; or one of
/// the two buttons of « Mes tampons », when there is a place for them, [own].
Future<int?> showStampDialog(
  BuildContext context, {
  required StampCatalog catalog,
  required int selected,
  required int rgb,
  OwnStamps? own,
}) => showDialog<int>(
  context: context,
  builder: (_) => FitDialog(
    child: _StampDialog(
      catalog: catalog,
      selected: selected,
      rgb: rgb,
      own: own,
    ),
  ),
);

/// Whether [stamp], just made or in hand, leaves « Mes tampons » for good.
Future<bool> confirmStampRemoval(
  BuildContext context,
  OwnStamp stamp,
  StampArt art,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => FitDialog(
        child: AlertDialog(
          key: const Key('removeStampDialog'),
          title: Text(trf('Retirer « {0} » ?', [stamp.label])),
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              galetOnDisc(
                StampPreview(stamp: art, rgb: 0, size: 72),
                spread: 6,
              ),
              const SizedBox(width: 16),
              Flexible(
                child: Text(
                  tr(
                    'Il quitte « Mes tampons ». Les dessins où tu l’as posé le gardent.',
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('cancelStampRemoval'),
              style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('Annuler')),
            ),
            FilledButton(
              key: const Key('confirmStampRemoval'),
              style: FilledButton.styleFrom(minimumSize: const Size(88, 48)),
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('Retirer ce tampon')),
            ),
          ],
        ),
      ),
    ) ??
    false;

/// The two buttons of « Mes tampons »: one makes a stamp of the drawing, the
/// other, there when the stamp in hand is one of them, takes it away.
class OwnStampButtons extends StatelessWidget {
  const OwnStampButtons({
    super.key,
    required this.onMake,
    required this.onRemove,
  });
  final VoidCallback? onMake;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        GaletWideButton(
          key: const Key('makeStamp'),
          name: tr('Mon dessin en tampon'),
          picture: const GaletPicture(art: EduArt.toStamp, size: 34),
          onPressed: onMake,
        ),
        if (onRemove != null)
          GaletWideButton(
            key: const Key('removeStamp'),
            name: tr('Retirer ce tampon'),
            picture: const GaletPicture(art: EduArt.eraser, size: 32),
            onPressed: onRemove,
          ),
      ],
    ),
  );
}

class _StampDialog extends StatefulWidget {
  const _StampDialog({
    required this.catalog,
    required this.selected,
    required this.rgb,
    required this.own,
  });
  final StampCatalog catalog;
  final OwnStamps? own;
  final int selected;
  final int rgb;

  @override
  State<_StampDialog> createState() => _StampDialogState();
}

class _StampDialogState extends State<_StampDialog> {
  late StampTheme _theme = StampTheme.holding(widget.catalog[widget.selected]);

  // Those of the child have a number for a name.
  OwnStamp? _own(StampArt stamp) => widget.own?.numbered(stamp.id);

  @override
  Widget build(BuildContext dialogContext) {
    final selected = widget.selected;
    return AlertDialog(
      key: const Key('stampDialog'),
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(tr('Choisis un tampon')),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StampThemeBar(
              catalog: widget.catalog,
              shown: _theme,
              own: widget.own,
              rgb: widget.rgb,
              onChanged: (theme) => setState(() => _theme = theme),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final stamp in _theme.of(widget.catalog, widget.own))
                  OutlinedButton(
                    key: Key('stamp-${stamp.key}'),
                    autofocus: stamp.id == selected,
                    onPressed: () => Navigator.pop(dialogContext, stamp.id),
                    // A tile of a panel of the pebbles: no line around it but
                    // for the chosen one.
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(104, 104),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      backgroundColor: stamp.id == selected
                          ? studioSelected
                          : Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: studioPanelCorners(18),
                      ),
                      side: stamp.id == selected
                          ? BorderSide(color: studioGreen, width: 2.5)
                          : BorderSide.none,
                    ),
                    // One name on the button itself, which keeps its own action:
                    // the picture and the written name under it only decorate.
                    child: Semantics(
                      label:
                          _own(stamp)?.label ??
                          trf('Tampon {0}', [stamp.label]),
                      selected: stamp.id == selected,
                      excludeSemantics: true,
                      child: SizedBox(
                        width: 92,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // On its light round in pebbles of the night: a
                            // stamp is drawn with a dark line.
                            galetOnDisc(
                              StampPreview(
                                stamp: stamp,
                                rgb: widget.rgb,
                                size: 60,
                              ),
                              spread: 4,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _own(stamp)?.label ?? stamp.label,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: galetText(
                                13,
                                bold: stamp.id == selected,
                                color: stamp.id == selected
                                    ? studioGreen
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (_theme == StampTheme.mine && widget.own != null)
              OwnStampButtons(
                onMake: () => Navigator.pop(dialogContext, makeOwnStamp),
                onRemove: widget.own!.numbered(selected) == null
                    ? null
                    : () => Navigator.pop(dialogContext, removeOwnStamp),
              ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(16),
      actions: [
        TextButton(
          key: const Key('cancelStamp'),
          style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(tr('Annuler')),
        ),
      ],
    );
  }
}

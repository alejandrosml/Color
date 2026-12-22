// SPDX-License-Identifier: MIT
import 'package:material_ui/material_ui.dart';

import 'fit_to_screen.dart';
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
  });
  final StampCatalog catalog;
  final StampTheme shown;
  final int rgb;
  final ValueChanged<StampTheme>? onChanged;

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
              child: galetOnDisc(
                StampPreview(
                  stamp: catalog.stamps.firstWhere((s) => s.key == theme.cover),
                  rgb: rgb,
                  size: 36,
                ),
                spread: 2,
              ),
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

/// Returns the chosen catalogue identifier, or null when cancelled.
Future<int?> showStampDialog(
  BuildContext context, {
  required StampCatalog catalog,
  required int selected,
  required int rgb,
}) => showDialog<int>(
  context: context,
  builder: (_) => FitDialog(
    child: _StampDialog(catalog: catalog, selected: selected, rgb: rgb),
  ),
);

class _StampDialog extends StatefulWidget {
  const _StampDialog({
    required this.catalog,
    required this.selected,
    required this.rgb,
  });
  final StampCatalog catalog;
  final int selected;
  final int rgb;

  @override
  State<_StampDialog> createState() => _StampDialogState();
}

class _StampDialogState extends State<_StampDialog> {
  late StampTheme _theme = StampTheme.named(
    widget.catalog[widget.selected]?.key ?? '',
  );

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
              rgb: widget.rgb,
              onChanged: (theme) => setState(() => _theme = theme),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final stamp in _theme.of(widget.catalog))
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
                      label: trf('Tampon {0}', [stamp.label]),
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
                              stamp.label,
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

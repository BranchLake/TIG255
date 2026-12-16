import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// "Källchip": a short source reference, e.g. "Källa: SR 15 · 7:41".
/// Tapping it opens the quoted passage. Blue like everything from the
/// library: a crisp tinted tag with a book icon.
class SourceChip extends StatelessWidget {
  const SourceChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.tooltip = 'Visa källtexten',
  });

  final String label;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    // The label follows the system text size in full and wraps to more
    // lines when it no longer fits.
    return ActionChip(
        avatar: Icon(
          Icons.menu_book_rounded,
          size: 18,
          color: palette.onCitation,
        ),
        label: Text(label),
        labelStyle: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: palette.onCitation),
        backgroundColor: palette.citation,
        tooltip: tooltip,
        onPressed: onPressed,
        side: BorderSide(color: palette.citationEdge, width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.tag),
        ),
        padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
    );
  }
}

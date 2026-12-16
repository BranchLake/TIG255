import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// "Källchip": a short source reference, e.g. "Källa: SR 15 · 7:41".
/// Tapping it opens the quoted passage. Blue like everything from the
/// library, with a chunky lip because it can be pressed.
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
    return ActionChip(
      avatar: Icon(Icons.menu_book_rounded,
          size: 18, color: palette.onCitation),
      label: Text(label),
      labelStyle: Theme.of(context)
          .textTheme
          .labelMedium
          ?.copyWith(color: palette.onCitation),
      backgroundColor: palette.citation,
      tooltip: tooltip,
      onPressed: onPressed,
      side: BorderSide(color: palette.citationEdge, width: 1.5),
      shape: KeycapBorder(
        side: BorderSide(color: palette.citationEdge, width: 1.5),
        radius: 14,
        lip: 3,
      ),
      padding: const EdgeInsets.fromLTRB(6, 6, 8, 9),
    );
  }
}

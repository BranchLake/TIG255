import 'package:material_ui/material_ui.dart';

/// "Källchip" from Figma: a short source reference, e.g.
/// "Källa: SR 15 · 7:41". Tapping it opens the quoted passage.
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
    // Shape, border and type come from the theme's chipTheme; the book
    // icon in civil defence blue marks a library source everywhere.
    final scheme = Theme.of(context).colorScheme;
    return ActionChip(
      avatar: Icon(Icons.menu_book_outlined, size: 18, color: scheme.primary),
      label: Text(label),
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }
}

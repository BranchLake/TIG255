import 'package:material_ui/material_ui.dart';

import '../../language.dart';

/// "Källchip" from Figma: a short source reference, e.g.
/// "Källa: SR 15 · 7:41". Tapping it opens the quoted passage.
class SourceChip extends StatelessWidget {
  const SourceChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onPressed;
  /// Null: "Visa källtexten".
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ActionChip(
      avatar: Icon(Icons.menu_book_outlined, size: 16, color: scheme.primary),
      label: Text(label),
      labelStyle: Theme.of(context).textTheme.labelMedium,
      tooltip: tooltip ?? tr('Visa källtexten', 'Show the source text'),
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: scheme.outlineVariant),
      shape: const StadiumBorder(),
    );
  }
}

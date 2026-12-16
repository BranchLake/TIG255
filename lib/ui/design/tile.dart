import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A tile: the app's pressable card. White on the grey page (graphite
/// with a hairline edge at night), tight corners and generous padding. It
/// dips a little while pressed, so a press is felt even before the next
/// screen opens.
///
/// Panels that only inform are flat and tinted instead; they have no
/// shadow and don't move.
class Tile extends StatefulWidget {
  const Tile({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.gradient,
    this.radius = Radii.card,
    this.padding = const EdgeInsets.all(16),
    this.shadows,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Defaults to [ShelterPalette.card].
  final Color? color;

  /// Paints over [color], e.g. the library's blue folder.
  final Gradient? gradient;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Replaces the card's own shadow, e.g. a phase's glow.
  final List<BoxShadow>? shadows;

  @override
  State<Tile> createState() => _TileState();
}

class _TileState extends State<Tile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pressed = _pressed && widget.onTap != null && !reduce;
    final radius = BorderRadius.circular(widget.radius);
    final coloured = widget.color != null || widget.gradient != null;
    return AnimatedScale(
      scale: pressed ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.color ?? palette.card,
          gradient: widget.gradient,
          borderRadius: radius,
          boxShadow: widget.shadows ?? palette.tileShadow,
          border: dark && !coloured
              ? Border.all(color: palette.hairline)
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (v) => setState(() => _pressed = v),
            borderRadius: radius,
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// A heading above a group: crisp and left-aligned, with room above it
/// and an optional count or icon at the end.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 28, 2, 10),
      child: Semantics(
        header: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

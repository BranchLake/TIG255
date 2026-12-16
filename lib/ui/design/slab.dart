import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A pressable card: the "keycap" with a hard bottom edge (see
/// [KeycapBorder]). It sinks onto its edge while pressed.
///
/// Everything that opens or does something on tap is a [Slab]; panels
/// that only inform are flat.
class Slab extends StatefulWidget {
  const Slab({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.radius = 20,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  State<Slab> createState() => _SlabState();
}

class _SlabState extends State<Slab> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shape = keycapCard(context,
        radius: widget.radius, pressed: _pressed && widget.onTap != null);
    return AnimatedPadding(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 90),
      // The card moves down by as much as its edge shrinks.
      padding: EdgeInsets.only(top: _pressed && widget.onTap != null ? 4 : 0),
      child: Material(
        color: widget.color ?? scheme.surfaceContainerLow,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          customBorder: shape,
          child: Padding(
            padding: widget.padding.add(EdgeInsets.only(bottom: shape.lip)),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

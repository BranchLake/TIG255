import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A pressable card: a chunky button with a thick bottom lip (see
/// [KeycapBorder]). It sinks onto its lip while pressed.
///
/// Everything that opens or does something on tap is a [Slab]; panels
/// that only inform are flat and tinted.
///
/// Neutral by default: the card colour with a soft outline and lip. Give
/// [color] and [lipColor] for a coloured key (no outline, a darker lip of
/// the same hue).
class Slab extends StatefulWidget {
  const Slab({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.lipColor,
    this.radius = 22,
    this.lip = 5,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final Color? lipColor;
  final double radius;
  final double lip;
  final EdgeInsetsGeometry padding;

  @override
  State<Slab> createState() => _SlabState();
}

class _SlabState extends State<Slab> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = ShelterPalette.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final pressed = _pressed && widget.onTap != null;
    final lip = pressed ? 1.0 : widget.lip;
    final shape = widget.lipColor != null
        ? KeycapBorder(
            radius: widget.radius,
            lip: lip,
            lipColor: widget.lipColor,
          )
        : KeycapBorder(
            side: BorderSide(color: palette.cardEdge, width: 2),
            radius: widget.radius,
            lip: lip,
            lipColor: palette.cardLip,
          );
    return AnimatedPadding(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 80),
      // The card moves down by as much as its lip shrinks.
      padding: EdgeInsets.only(top: widget.lip - lip),
      child: Material(
        color: widget.color ?? scheme.surfaceContainerLow,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          customBorder: shape,
          child: Padding(
            padding: widget.padding.add(EdgeInsets.only(bottom: lip)),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

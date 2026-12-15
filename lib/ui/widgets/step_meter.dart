import 'package:material_ui/material_ui.dart';

import '../theme/shelter_theme.dart';

/// "Stegmätaren": one block per step, filled with the signal orange when
/// the step is ticked, hollow when it isn't. Fill and outline differ in
/// shape, not only in color, and the "X av Y" text next to it carries the
/// same information for screen readers, so the meter itself is hidden from
/// them.
class StepMeter extends StatelessWidget {
  const StepMeter({
    super.key,
    required this.done,
    required this.total,
    this.height = 10,
  });

  final int done;
  final int total;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (total <= 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final signal = ShelterColors.of(context).signal;
    final radius = BorderRadius.circular(Radii.mark);
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: Space.xs),
              Expanded(
                child: DecoratedBox(
                  decoration: i < done
                      ? BoxDecoration(color: signal, borderRadius: radius)
                      : BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(color: scheme.outline, width: 1.5),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

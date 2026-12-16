import 'package:material_ui/material_ui.dart';

/// The shared-element flight of a phase's big number between its card on
/// the Guide and the phase page. With reduced motion (system "remove
/// animations") there is no [Hero] at all, so nothing flies.
class PhaseRingHero extends StatelessWidget {
  const PhaseRingHero({super.key, required this.phaseId, required this.child});

  final String phaseId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return Hero(tag: 'phase-ring-$phaseId', child: child);
  }
}

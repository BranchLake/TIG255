import 'package:material_ui/material_ui.dart';

import '../theme/shelter_theme.dart';
import '../widgets/step_meter.dart';

/// Layout of a "Gör appen redo" step and the profile form: an optional
/// step label ("Steg 1 av 3"), a heading and scrolling content, with the
/// buttons kept at the bottom.
class StepLayout extends StatelessWidget {
  const StepLayout({
    super.key,
    this.stepLabel,
    required this.heading,
    required this.content,
    required this.actions,
  });

  final String? stepLabel;
  final String heading;
  final List<Widget> content;
  final List<Widget> actions;

  /// "Steg 2 av 3" as (2, 3), for the step meter.
  static (int, int)? _position(String? label) {
    final m = RegExp(r'(\d+) av (\d+)').firstMatch(label ?? '');
    if (m == null) return null;
    return (int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final position = _position(stepLabel);
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  Space.l, Space.xl, Space.l, Space.l),
              children: [
                if (stepLabel != null) ...[
                  Text(
                    stepLabel!,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (position != null) ...[
                    const SizedBox(height: Space.s),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(
                        width: 40.0 * position.$2,
                        child: StepMeter(
                            done: position.$1, total: position.$2, height: 6),
                      ),
                    ),
                  ],
                  const SizedBox(height: Space.l),
                ],
                Text(heading, style: theme.textTheme.headlineMedium),
                for (final child in content) ...[
                  const SizedBox(height: Space.l),
                  child,
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                Space.l, Space.s, Space.l, Space.l),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(height: Space.s),
                  actions[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

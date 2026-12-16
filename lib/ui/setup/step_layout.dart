import 'package:material_ui/material_ui.dart';

import '../design/progress.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (stepLabel != null) ...[
                  Text(
                    stepLabel!,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (_progress(stepLabel!) case (final step, final count)) ...[
                    const SizedBox(height: 8),
                    _StepPills(step: step, count: count),
                  ],
                  const SizedBox(height: 16),
                ],
                Text(heading, style: theme.textTheme.headlineMedium),
                for (final child in content) ...[
                  const SizedBox(height: 12),
                  child,
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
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

/// "Steg 2 av 3" as (2, 3).
(int, int)? _progress(String label) {
  final m = RegExp(r'^Steg (\d+) av (\d+)$').firstMatch(label);
  if (m == null) return null;
  return (int.parse(m[1]!), int.parse(m[2]!));
}

/// The setup steps as fat pills: done and current filled, the rest
/// empty.
class _StepPills extends StatelessWidget {
  const _StepPills({required this.step, required this.count});

  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= count; i++) ...[
          if (i > 1) const SizedBox(width: 6),
          Expanded(
            child: ProgressPill(
                value: i <= step ? 1 : 0,
                height: 8,
                color: Theme.of(context).colorScheme.onSurface,
              ),
          ),
        ],
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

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
                  const SizedBox(height: 12),
                ],
                Text(
                  heading,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final child in content) ...[
                  const SizedBox(height: 12),
                  child,
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(height: buttonSpacing),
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

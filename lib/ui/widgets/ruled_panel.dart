import 'package:material_ui/material_ui.dart';

import '../theme/shelter_theme.dart';

/// Whose words a panel holds. The left rule tells them apart at a glance:
/// blue for the library (the source of truth), violet for AI, and grey
/// for messages from the app itself.
enum PanelVoice { library, ai, app }

/// A panel with a colored rule down its left edge.
class RuledPanel extends StatelessWidget {
  const RuledPanel({
    super.key,
    required this.voice,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(Space.l, Space.m, Space.m, Space.m),
    this.filled = true,
  });

  final PanelVoice voice;
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Without a fill, only the rule shows (e.g. a quote inside a card).
  final bool filled;

  static Color ruleColor(ColorScheme s, PanelVoice voice) => switch (voice) {
        PanelVoice.library => s.primary,
        PanelVoice.ai => s.tertiary,
        PanelVoice.app => s.outline,
      };

  static Color fillColor(ColorScheme s, PanelVoice voice) => switch (voice) {
        PanelVoice.library => ShelterTheme.cardColor(s),
        PanelVoice.ai => s.tertiaryContainer,
        PanelVoice.app => s.secondaryContainer,
      };

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(filled ? Radii.control : Radii.mark);
    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: filled ? fillColor(s, voice) : null,
          borderRadius: radius,
        ),
        child: Stack(
          children: [
            Padding(
              padding: filled
                  ? padding
                  : const EdgeInsetsDirectional.only(start: Space.m + 4),
              child: child,
            ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 4,
              child: ColoredBox(color: ruleColor(s, voice)),
            ),
          ],
        ),
      ),
    );
  }
}

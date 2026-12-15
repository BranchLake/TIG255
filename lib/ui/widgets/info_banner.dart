import 'package:material_ui/material_ui.dart';

import '../theme/shelter_theme.dart';
import 'ruled_panel.dart';

/// "Infobanner" from Figma: a message from the app with an info icon.
/// A [warning] (e.g. nothing can be saved) uses the error colors.
class InfoBanner extends StatelessWidget {
  const InfoBanner(
    this.text, {
    super.key,
    this.icon = Icons.info_outline,
    this.warning = false,
  });

  final String text;
  final IconData icon;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final fg = warning ? s.onErrorContainer : s.onSecondaryContainer;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 22, color: warning ? fg : s.primary),
        ),
        const SizedBox(width: Space.m),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
    if (!warning) return RuledPanel(voice: PanelVoice.app, child: row);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: s.errorContainer,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: Padding(padding: const EdgeInsets.all(Space.m), child: row),
    );
  }
}

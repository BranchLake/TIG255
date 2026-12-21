import 'package:material_ui/material_ui.dart';

import '../../equipment/equipment_controller.dart';
import '../../language.dart';

/// The "Koppla till steg" picker for a photo. "Ingen koppling" comes first,
/// then one row per step, with a line between the rows. The row of
/// [currentStepId] is marked as chosen. Long lists scroll under the title.
///
/// Returns the chosen step, or a [StepOption] with an empty id for
/// "Ingen koppling". Null when the user cancels.
Future<StepOption?> showStepLinkPicker(
  BuildContext context, {
  required List<StepOption> steps,
  required String? currentStepId,
}) {
  return showDialog<StepOption>(
    context: context,
    builder: (ctx) =>
        StepLinkPickerDialog(steps: steps, currentStepId: currentStepId),
  );
}

class StepLinkPickerDialog extends StatelessWidget {
  const StepLinkPickerDialog({
    super.key,
    required this.steps,
    required this.currentStepId,
  });

  final List<StepOption> steps;
  final String? currentStepId;

  /// The value returned for "Ingen koppling".
  static const noLink = StepOption('', '');

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // A step id that no longer exists counts as no link.
    final current = steps.any((s) => s.id == currentStepId)
        ? currentStepId
        : null;
    return AlertDialog(
      title: Text(tr('Koppla till steg', 'Link to step')),
      contentPadding: const EdgeInsets.only(top: 12),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(height: 1),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  _Row(
                    key: const ValueKey('step-option-none'),
                    icon: Icons.link_off,
                    iconColor: scheme.onSurfaceVariant,
                    title: tr('Ingen koppling', 'No link'),
                    subtitle: tr(
                      'Fotot hör inte till något steg',
                      'The photo belongs to no step',
                    ),
                    selected: current == null,
                    onTap: () => Navigator.of(context).pop(noLink),
                  ),
                  // A full line and a heading set "Ingen koppling" apart
                  // from the steps.
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
                    child: Text(
                      tr('Steg i guiden', 'Guide steps'),
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: scheme.primary),
                    ),
                  ),
                  for (final (i, s) in steps.indexed) ...[
                    if (i > 0)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    _Row(
                      key: ValueKey('step-option-${s.id}'),
                      icon: Icons.checklist,
                      iconColor: scheme.primary,
                      title: s.title,
                      selected: s.id == current,
                      onTap: () => Navigator.of(context).pop(s),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Avbryt', 'Cancel')),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Its own Material, so the highlight and the ripple are painted inside
    // the scrolling list, not on the dialog behind it.
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          minTileHeight: 56,
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          selected: selected,
          selectedColor: scheme.onSecondaryContainer,
          selectedTileColor: scheme.secondaryContainer,
          leading: Icon(icon, color: selected ? null : iconColor),
          title: Text(
            title,
            style: selected
                ? const TextStyle(fontWeight: FontWeight.bold)
                : null,
          ),
          subtitle: subtitle == null ? null : Text(subtitle!),
          trailing: Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: selected ? scheme.primary : scheme.outline,
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

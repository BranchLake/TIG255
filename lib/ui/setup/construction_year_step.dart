import 'package:material_ui/material_ui.dart';

import '../widgets/info_banner.dart';
import 'step_layout.dart';

/// Step 3 of "Gör appen redo" (Figma 1.3), reached through "Vet inte".
///
/// The AI guess (Hög / Medel / Låg with evidence) is Issue #10 and doesn't
/// exist yet, so this screen never shows invented guesses.
class ConstructionYearStep extends StatelessWidget {
  const ConstructionYearStep({
    super.key,
    required this.onContinueWithoutYear,
    required this.onBack,
  });

  final VoidCallback onContinueWithoutYear;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return StepLayout(
      stepLabel: 'Steg 3 av 3',
      heading: 'Vilket byggår stämmer bäst?',
      content: const [
        InfoBanner(
          'AI-gissning av byggåret finns inte i appen än. Om du hittar '
          'byggåret kan du gå tillbaka och skriva in det. Du kan också '
          'fortsätta utan byggår och ange det senare under Mer.',
        ),
      ],
      actions: [
        FilledButton(
          onPressed: onContinueWithoutYear,
          child: const Text('Fortsätt utan byggår'),
        ),
        TextButton(
          onPressed: onBack,
          child: const Text('Tillbaka och ange byggår'),
        ),
      ],
    );
  }
}

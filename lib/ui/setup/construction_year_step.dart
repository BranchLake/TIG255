import 'package:material_ui/material_ui.dart';

import '../widgets/info_banner.dart';
import 'step_layout.dart';
import 'year_guess_page.dart';

/// Step 3 of "Gör appen redo" (Figma 1.3), reached through "Vet inte".
///
/// The guess itself (Hög / Medel / Låg with evidence and sources) is
/// [YearGuessPage]. The user always chooses; nothing is saved by itself.
class ConstructionYearStep extends StatelessWidget {
  const ConstructionYearStep({
    super.key,
    required this.onContinueWithoutYear,
    required this.onBack,
    this.onYearChosen,
  });

  final VoidCallback onContinueWithoutYear;
  final VoidCallback onBack;

  /// Called with the year the user picked or typed in the guess flow.
  /// The button that opens the flow is hidden when this is null.
  final ValueChanged<int>? onYearChosen;

  Future<void> _guess(BuildContext context) async {
    final year = await pickYearWithGuess(context);
    if (year != null) onYearChosen?.call(year);
  }

  @override
  Widget build(BuildContext context) {
    return StepLayout(
      stepLabel: 'Steg 3 av 3',
      heading: 'Vilket byggår stämmer bäst?',
      content: [
        InfoBanner(
          onYearChosen == null
              ? 'AI-gissning av byggåret finns inte i appen än. Om du hittar '
                  'byggåret kan du gå tillbaka och skriva in det. Du kan '
                  'också fortsätta utan byggår och ange det senare under Mer.'
              : 'Appen kan föreslå några årsintervall utifrån en beskrivning '
                  'eller bilder, med källor. Du väljer själv. Du kan också '
                  'fortsätta utan byggår och ange det senare under Mer.',
        ),
      ],
      actions: [
        if (onYearChosen != null)
          FilledButton(
            onPressed: () => _guess(context),
            child: const Text('Gissa byggåret'),
          ),
        onYearChosen != null
            ? OutlinedButton(
                onPressed: onContinueWithoutYear,
                child: const Text('Fortsätt utan byggår'),
              )
            : FilledButton(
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

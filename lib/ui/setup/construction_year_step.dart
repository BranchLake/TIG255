import 'package:material_ui/material_ui.dart';

import '../../language.dart';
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
      stepLabel: tr('Steg 3 av 3', 'Step 3 of 3'),
      heading: tr('Vilket byggår stämmer bäst?', 'Which build year fits best?'),
      content: [
        InfoBanner(
          onYearChosen == null
              ? tr(
                  'AI-gissning av byggåret finns inte i appen än. Om du hittar '
                      'byggåret kan du gå tillbaka och skriva in det. Du kan '
                      'också fortsätta utan byggår och ange det senare under '
                      'Mer.',
                  'AI guessing of the build year is not in the app yet. If '
                      'you find the build year you can go back and enter it. '
                      'You can also continue without a build year and enter '
                      'it later under More.')
              : tr(
                  'Appen kan föreslå några årsintervall utifrån en beskrivning '
                      'eller bilder, med källor. Du väljer själv. Du kan också '
                      'fortsätta utan byggår och ange det senare under Mer.',
                  'The app can suggest a few year ranges from a description '
                      'or pictures, with sources. You choose yourself. You can '
                      'also continue without a build year and enter it later '
                      'under More.'),
        ),
      ],
      actions: [
        if (onYearChosen != null)
          FilledButton(
            onPressed: () => _guess(context),
            child: Text(tr('Gissa byggåret', 'Guess the build year')),
          ),
        onYearChosen != null
            ? OutlinedButton(
                onPressed: onContinueWithoutYear,
                child: Text(tr('Fortsätt utan byggår', 'Continue without build year')),
              )
            : FilledButton(
                onPressed: onContinueWithoutYear,
                child: Text(tr('Fortsätt utan byggår', 'Continue without build year')),
              ),
        TextButton(
          onPressed: onBack,
          child: Text(tr('Tillbaka och ange byggår', 'Back and enter build year')),
        ),
      ],
    );
  }
}

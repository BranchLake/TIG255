import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../widgets/shelter_app_bar.dart';
import '../widgets/storage_warning_banner.dart';
import 'construction_year_step.dart';
import 'model_step.dart';
import 'profile_form.dart';

/// "Gör appen redo": the first-launch flow, shown until the profile has
/// `setupCompleted`. Finishing it saves the profile, and the app then
/// shows the main shell.
class SetupFlow extends StatefulWidget {
  const SetupFlow({super.key, this.initialStep = 0});

  /// 0, 1 or 2 (steps 1–3). For screenshots and tests.
  final int initialStep;

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> {
  late int _step = widget.initialStep;

  /// What the user typed in step 2, kept while they visit step 3.
  ShelterProfile? _draft;

  void _goTo(int step) => setState(() => _step = step);

  void _finish(ProfileValues values) {
    final scope = AppScope.of(context);
    final current = scope.profile.value;
    try {
      // editionId stays SR15: the rule set is derived from the year.
      scope.profile.save(current.copyWith(
        name: values.name,
        places: values.places,
        constructionYear: values.constructionYear,
        setupCompleted: true,
      ));
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(tr('Kunde inte spara profilen. Försök igen.',
                'Could not save the profile. Try again.'))),
      );
    }
  }

  void _unknownYear(ProfileValues values) {
    final base = _draft ?? AppScope.of(context).profile.value;
    setState(() {
      _draft = base.copyWith(
        name: values.name,
        places: values.places,
        constructionYear: null,
      );
      _step = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft ?? AppScope.of(context).profile.value;
    return PopScope(
      // Android back goes one step back instead of leaving the app.
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) _goTo(_step - 1);
      },
      child: Scaffold(
        appBar: ShelterAppBar(title: tr('Gör appen redo', 'Get the app ready')),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const StorageWarningBanner(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            ),
            Expanded(child: _stepBody(draft)),
          ],
        ),
      ),
    );
  }

  Widget _stepBody(ShelterProfile draft) {
    return switch (_step) {
      0 => ModelStep(onNext: () => _goTo(1)),
      1 => ProfileForm(
          // A new key per visit, so the fields start from the draft.
          key: ValueKey(draft),
          initial: draft,
          stepLabel: tr('Steg 2 av 3', 'Step 2 of 3'),
          submitLabel: tr('Fortsätt', 'Continue'),
          onSubmit: _finish,
          onUnknownYear: _unknownYear,
        ),
      _ => ConstructionYearStep(
          onBack: () => _goTo(1),
          onYearChosen: (year) => _finish((
            name: draft.name,
            places: draft.places,
            constructionYear: year,
          )),
          onContinueWithoutYear: () => _finish((
            name: draft.name,
            places: draft.places,
            constructionYear: null,
          )),
        ),
    };
  }
}

import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../setup/profile_form.dart';
import '../state/app_scope.dart';
import '../widgets/shelter_app_bar.dart';

/// Edits the shelter profile from Mer, with the same form as step 2 of
/// "Gör appen redo". Saving goes back to Mer.
class ProfileEditPage extends StatelessWidget {
  const ProfileEditPage({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = AppScope.of(context).profile;
    return Scaffold(
      appBar: ShelterAppBar(
          title: tr('Skyddsrumsprofil', 'Shelter profile'), showSymbol: false),
      body: ProfileForm(
        initial: profile.value,
        submitLabel: tr('Spara', 'Save'),
        guessYearInForm: true,
        onSubmit: (values) {
          final messenger = ScaffoldMessenger.of(context);
          try {
            profile.save(
              profile.value.copyWith(
                name: values.name,
                places: values.places,
                constructionYear: values.constructionYear,
              ),
            );
          } catch (_) {
            messenger.showSnackBar(
              SnackBar(
                content: Text(tr('Kunde inte spara profilen. Försök igen.',
                    'Could not save the profile. Try again.')),
              ),
            );
            return;
          }
          Navigator.of(context).pop();
          messenger.showSnackBar(
            SnackBar(
                content: Text(tr('Profilen är sparad', 'The profile is saved'))),
          );
        },
      ),
    );
  }
}

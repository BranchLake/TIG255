import 'package:material_ui/material_ui.dart';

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
      appBar: const ShelterAppBar(title: 'Skyddsrumsprofil', showSymbol: false),
      body: ProfileForm(
        initial: profile.value,
        submitLabel: 'Spara',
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
              const SnackBar(
                content: Text('Kunde inte spara profilen. Försök igen.'),
              ),
            );
            return;
          }
          Navigator.of(context).pop();
          messenger.showSnackBar(
            const SnackBar(content: Text('Profilen är sparad')),
          );
        },
      ),
    );
  }
}

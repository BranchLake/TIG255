import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../storage/storage.dart';
import 'profile_validation.dart';
import 'step_layout.dart';

/// The values the form produces. Empty fields are null.
typedef ProfileValues = ({String? name, int? places, int? constructionYear});

/// "Om ert skyddsrum" (Figma 1.2): name or address, places and
/// construction year. Used in step 2 of "Gör appen redo" and, without the
/// step label and the "Vet inte" button, to edit the profile from Mer.
class ProfileForm extends StatefulWidget {
  const ProfileForm({
    super.key,
    required this.initial,
    required this.submitLabel,
    required this.onSubmit,
    this.stepLabel,
    this.onUnknownYear,
  });

  /// Values to start with.
  final ShelterProfile initial;

  final String submitLabel;
  final String? stepLabel;

  /// Called with valid values when the user taps the submit button.
  final ValueChanged<ProfileValues> onSubmit;

  /// Called when the user taps "Vet inte byggåret", with
  /// the name and places (the year is left out). Hidden when null.
  final ValueChanged<ProfileValues>? onUnknownYear;

  static const nameFieldKey = Key('profile-name');
  static const placesFieldKey = Key('profile-places');
  static const yearFieldKey = Key('profile-year');

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial.name ?? '');
  late final _places =
      TextEditingController(text: widget.initial.places?.toString() ?? '');
  late final _year = TextEditingController(
      text: widget.initial.constructionYear?.toString() ?? '');

  bool _skipYearCheck = false;

  @override
  void dispose() {
    _name.dispose();
    _places.dispose();
    _year.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    widget.onSubmit((
      name: parseOptionalText(_name.text),
      places: parseOptionalInt(_places.text),
      constructionYear: parseOptionalInt(_year.text),
    ));
  }

  void _unknownYear() {
    // The year is what the user doesn't know, so don't check it.
    _skipYearCheck = true;
    final valid = _formKey.currentState!.validate();
    _skipYearCheck = false;
    if (!valid) return;
    widget.onUnknownYear!((
      name: parseOptionalText(_name.text),
      places: parseOptionalInt(_places.text),
      constructionYear: null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final digitsOnly = FilteringTextInputFormatter.digitsOnly;
    return Form(
      key: _formKey,
      child: StepLayout(
        stepLabel: widget.stepLabel,
        heading: 'Om ert skyddsrum',
        content: [
          _LabeledField(
            label: 'Namn eller adress',
            child: TextFormField(
              key: ProfileForm.nameFieldKey,
              controller: _name,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'T.ex. Källaren, Storgatan 4',
              ),
            ),
          ),
          _LabeledField(
            label: 'Antal platser',
            child: TextFormField(
              key: ProfileForm.placesFieldKey,
              controller: _places,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [digitsOnly],
              validator: validatePlaces,
              decoration: const InputDecoration(hintText: 'T.ex. 60'),
            ),
          ),
          _LabeledField(
            label: 'Byggår',
            child: TextFormField(
              key: ProfileForm.yearFieldKey,
              controller: _year,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              validator: (text) =>
                  _skipYearCheck ? null : validateConstructionYear(text),
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(hintText: 'T.ex. 1972'),
            ),
          ),
          if (widget.onUnknownYear != null)
            OutlinedButton(
              onPressed: _unknownYear,
              child: const Text('Vet inte byggåret'),
            ),
        ],
        actions: [
          FilledButton(
            onPressed: _submit,
            child: Text(widget.submitLabel),
          ),
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

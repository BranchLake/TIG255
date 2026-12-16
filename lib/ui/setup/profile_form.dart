import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../guide/edition_rule.dart';
import '../../language.dart';
import '../guide/source_passage_page.dart';
import '../state/app_scope.dart';
import '../widgets/source_chip.dart';
import 'year_guess_page.dart';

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
    this.guessYearInForm = false,
  });

  /// In the profile editor: "Vet inte byggåret" opens the guess flow and
  /// puts the chosen year in the field, and the rule set for the year is
  /// shown under it. Takes the place of [onUnknownYear].
  final bool guessYearInForm;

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
  void initState() {
    super.initState();
    _year.addListener(() {
      if (widget.guessYearInForm) setState(() {});
    });
  }

  Future<void> _guessYear() async {
    final year = await pickYearWithGuess(context);
    if (year == null || !mounted) return;
    _year.text = year.toString();
  }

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
        heading: tr('Om ert skyddsrum', 'About your shelter'),
        content: [
          _LabeledField(
            label: tr('Namn eller adress', 'Name or address'),
            child: TextFormField(
              key: ProfileForm.nameFieldKey,
              controller: _name,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: tr('T.ex. Källaren, Storgatan 4', 'E.g. The basement, Storgatan 4'),
              ),
            ),
          ),
          _LabeledField(
            label: tr('Antal platser', 'Number of places'),
            child: TextFormField(
              key: ProfileForm.placesFieldKey,
              controller: _places,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [digitsOnly],
              validator: validatePlaces,
              decoration: InputDecoration(hintText: tr('T.ex. 60', 'E.g. 60')),
            ),
          ),
          _LabeledField(
            label: tr('Byggår', 'Build year'),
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
              decoration: InputDecoration(hintText: tr('T.ex. 1972', 'E.g. 1972')),
            ),
          ),
          if (widget.guessYearInForm) ...[
            _RuleSetInfo(year: int.tryParse(_year.text.trim())),
            OutlinedButton(
              onPressed: _guessYear,
              child: Text(tr('Hjälp mig gissa byggåret', 'Help me guess the build year')),
            ),
          ] else if (widget.onUnknownYear != null)
            OutlinedButton(
              onPressed: _unknownYear,
              child: Text(tr('Vet inte byggåret', 'I do not know the build year')),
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

/// "Byggt enligt TB 78 (typ 2)" with the SK16:1 source chip, for a valid
/// year. Nothing for an empty or out-of-range year.
class _RuleSetInfo extends StatelessWidget {
  const _RuleSetInfo({required this.year});

  final int? year;

  static const ruleSetKey = Key('profile-rule-set');

  @override
  Widget build(BuildContext context) {
    final y = year;
    final match = y == null || y < 1000 ? null : EditionRule.forYear(y);
    if (match == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final library = AppScope.of(context).guide.content?.library;
    return Column(
      key: ruleSetKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Byggt enligt ${match.ruleSetName} (typ ${match.shelterType})',
              'Built to ${match.ruleSetName} (type ${match.shelterType})'),
          style: theme.textTheme.titleSmall,
        ),
        if (match.ambiguous)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              tr(
                  'Kontrollera – skiljer sig mellan årgångar '
                      '(${match.otherCandidate!.name} eller ${match.ruleSetName})',
                  'Check – differs between years '
                      '(${match.otherCandidate!.name} or ${match.ruleSetName})'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: SourceChip(
            label: tr('Källa: SK 16 · 1', 'Source: SK 16 · 1'),
            onPressed: library == null
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SourcePassagePage(
                          library: library,
                          sectionId: match.sourceSectionId,
                        ),
                      ),
                    ),
          ),
        ),
      ],
    );
  }
}

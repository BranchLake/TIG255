/// Validation for the profile form ("Om ert skyddsrum"). Every message is
/// Swedish. Empty fields are allowed: all profile fields are optional.
library;

/// The first year a construction year may have (the first shelter rules).
const firstConstructionYear = 1938;

/// Null when [text] is empty or a positive whole number.
String? validatePlaces(String? text) {
  final value = text?.trim() ?? '';
  if (value.isEmpty) return null;
  final places = int.tryParse(value);
  if (places == null || places <= 0) {
    return 'Ange antal platser som ett heltal större än 0.';
  }
  return null;
}

/// Null when [text] is empty or a four-digit year from 1938 to
/// [currentYear] (defaults to this year).
String? validateConstructionYear(String? text, {int? currentYear}) {
  final value = text?.trim() ?? '';
  if (value.isEmpty) return null;
  final maxYear = currentYear ?? DateTime.now().year;
  final year = int.tryParse(value);
  if (value.length != 4 ||
      year == null ||
      year < firstConstructionYear ||
      year > maxYear) {
    return 'Ange byggåret med fyra siffror, '
        'mellan $firstConstructionYear och $maxYear.';
  }
  return null;
}

/// The trimmed text as an int, or null when empty or invalid.
int? parseOptionalInt(String text) => int.tryParse(text.trim());

/// The trimmed text, or null when empty.
String? parseOptionalText(String text) {
  final value = text.trim();
  return value.isEmpty ? null : value;
}

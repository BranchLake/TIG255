/// Number formatting in the app's language. Swedish: decimal comma, space
/// before units and `%`. English: decimal point, no space before `%`.
///
/// The space is a no-break space, so `2,6 GB` never wraps between number
/// and unit.
library;

import '../language.dart';

/// `2.58` → `2,6 GB` (English: `2.6 GB`).
String formatGb(double gb) {
  final n = gb.toStringAsFixed(1);
  return '${isEnglish ? n : n.replaceAll('.', ',')} GB';
}

/// `45` → `45 %` (English: `45%`).
String formatPercent(int percent) =>
    isEnglish ? '$percent%' : '$percent %';

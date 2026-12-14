/// Swedish number formatting: decimal comma, space before units and `%`.
///
/// The space is a no-break space, so `2,6 GB` never wraps between number
/// and unit.
library;

/// `2.58` → `2,6 GB`.
String formatGb(double gb) =>
    '${gb.toStringAsFixed(1).replaceAll('.', ',')}\u00A0GB';

/// `45` → `45 %`.
String formatPercent(int percent) => '$percent\u00A0%';

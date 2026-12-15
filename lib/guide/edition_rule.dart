/// Fixed rule that maps a construction year to a rule set (regelverk) and
/// to the guide edition, if the app has a step list for it (Issue #10).
library;

/// Library section the table below is taken from.
const editionRuleSourceSectionId = 'SK16:1';

/// One row of the table in SK16:1.
class RuleSet {
  const RuleSet({
    required this.id,
    required this.name,
    required this.shelterType,
    required this.from,
    required this.to,
  });

  /// The label used in SK16:1, e.g. `TB74`.
  final String id;

  /// Display name, e.g. `TB 74`.
  final String name;

  /// Shelter type 0-3.
  final int shelterType;

  /// First year (inclusive).
  final int from;

  /// Last year the rules applied (inclusive, as printed in SK16:1);
  /// null means still in force.
  final int? to;
}

class RuleSetMatch {
  const RuleSetMatch({
    required this.ruleSet,
    required this.ambiguous,
    this.otherCandidate,
    this.guideEditionId,
    this.sourceSectionId = editionRuleSourceSectionId,
  });

  final RuleSet ruleSet;

  /// True for a boundary year where two rule sets meet.
  final bool ambiguous;

  /// The other rule set when [ambiguous].
  final RuleSet? otherCandidate;

  /// `SR15` for 1992 and later, otherwise null (no step list).
  final String? guideEditionId;

  final String sourceSectionId;

  String get ruleSetId => ruleSet.id;
  String get ruleSetName => ruleSet.name;
  int get shelterType => ruleSet.shelterType;
}

class EditionRule {
  const EditionRule._();

  // Verified against SK16:1 ("Regelverk / Giltighetstid"):
  // A6 1938-1940, S3 1940-1945, S7 1945-1950, Askr 1950-1961,
  // Nskr 1961-1974, TB74 1974-1978, TB78 1978-1992, SR 1992-.
  // The dispens rows are exceptions, not rule sets, and are left out.
  // Shelter types (0-3) are the app's own grouping.
  static const table = <RuleSet>[
    RuleSet(id: 'A6', name: 'A 6', shelterType: 0, from: 1938, to: 1940),
    RuleSet(id: 'S3', name: 'S 3', shelterType: 0, from: 1940, to: 1945),
    RuleSet(id: 'S7', name: 'S 7', shelterType: 1, from: 1945, to: 1950),
    RuleSet(id: 'Askr', name: 'Askr', shelterType: 1, from: 1950, to: 1961),
    RuleSet(id: 'Nskr', name: 'Nskr', shelterType: 2, from: 1961, to: 1974),
    RuleSet(id: 'TB74', name: 'TB 74', shelterType: 2, from: 1974, to: 1978),
    RuleSet(id: 'TB78', name: 'TB 78', shelterType: 2, from: 1978, to: 1992),
    RuleSet(id: 'SR', name: 'SR', shelterType: 3, from: 1992, to: null),
  ];

  static const _srEdition = 'SR15';

  /// Null before 1938 or after [now]'s year (default: today).
  static RuleSetMatch? forYear(int year, {int? currentYear}) {
    final last = currentYear ?? DateTime.now().year;
    if (year < table.first.from || year > last) return null;
    // The later set wins at a boundary; the earlier one is the other candidate.
    var index = 0;
    for (var i = 0; i < table.length; i++) {
      if (year >= table[i].from) index = i;
    }
    final set = table[index];
    final boundary = index > 0 && year == set.from;
    return RuleSetMatch(
      ruleSet: set,
      ambiguous: boundary,
      otherCandidate: boundary ? table[index - 1] : null,
      guideEditionId: year >= 1992 ? _srEdition : null,
    );
  }
}

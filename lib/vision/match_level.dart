/// How alike a photo and a library figure are, in words (never percent).
enum MatchLevel {
  strong('Stark likhet'),
  some('Viss likhet'),
  weak('Svag likhet');

  const MatchLevel(this.label);

  /// The Swedish text shown to the user.
  final String label;
}

/// Cosine score from which a match is "Stark likhet". Tuned by eye; to be
/// checked on a phone with real photos.
const strongMatchThreshold = 0.75;

/// Cosine score from which a match is "Viss likhet".
const someMatchThreshold = 0.55;

MatchLevel matchLevelOf(double score) {
  if (score >= strongMatchThreshold) return MatchLevel.strong;
  if (score >= someMatchThreshold) return MatchLevel.some;
  return MatchLevel.weak;
}

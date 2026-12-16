import '../language.dart';

/// How alike a photo and a library figure are, in words (never percent).
enum MatchLevel {
  strong('Stark likhet', 'Strong likeness'),
  some('Viss likhet', 'Some likeness'),
  weak('Svag likhet', 'Weak likeness');

  const MatchLevel(this.svLabel, this.enLabel);

  /// The Swedish text, for the AI (which always works in Swedish).
  final String svLabel;
  final String enLabel;

  /// The text shown to the user, in the app's language.
  String get label => tr(svLabel, enLabel);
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

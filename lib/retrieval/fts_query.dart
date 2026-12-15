/// Turns free user text into safe FTS5 query expressions for the library's
/// `chunks_fts` table (tokenizer `unicode61 remove_diacritics 0`).
///
/// - Every token is quoted, so FTS5 syntax in user text (`7:41` reads as
///   column:term, `AND`, `NEAR`, `*`, `"`) can never break the query.
/// - Word tokens of 3+ letters are prefix phrases (`"vattenkärl"*`): there
///   is no stemming, so this lets `vattenkärl` match `vattenkärlen`.
/// - Section references (`7:41`, `SR15:7:41`, `4:14:03`, `9:31a`) are
///   exact phrases, and are also looked up as section ids/numbers.
/// - Swedish stop words are left out, unless the query has nothing else.
/// - å, ä and ö are kept: the tokenizer does not fold them.
class FtsQuery {
  FtsQuery._(List<QueryToken> tokens) : tokens = List.unmodifiable(tokens);

  /// At most this many distinct tokens are used; the rest are ignored.
  static const maxTokens = 20;

  /// Input beyond this many characters is ignored.
  static const maxInputLength = 1000;

  /// Common Swedish words that carry no search meaning.
  static const stopWords = {
    'och', 'i', 'på', 'att', 'en', 'ett', 'det', 'som', 'för', 'av', //
    'med', 'till', 'om', 'är', 'hur', 'vad', 'ska', 'jag', 'vi', 'de', //
    'den', 'du', 'man', 'kan', 'har', 'så', 'där', 'när', 'vid', 'från', //
    'eller', 'min', 'mitt', 'mina', 'vår', 'vårt', 'våra', 'sig', 'var', //
  };

  // A section reference: alphanumeric parts joined by ':' (slugs may
  // contain '-'), e.g. 7:41, sr15:7:41, 9:31a, mcf0197:iordningstallande.
  static final _reference = RegExp(
    r'^[\p{L}\p{N}]+(?::[\p{L}\p{N}][\p{L}\p{N}-]*)+$',
    unicode: true,
  );
  static final _word = RegExp(r'[\p{L}\p{N}]+', unicode: true);
  static final _edgePunctuation = RegExp(
    r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$',
    unicode: true,
  );
  static final _digits = RegExp(r'^\p{N}+$', unicode: true);

  /// The distinct tokens of the query, in input order.
  final List<QueryToken> tokens;

  /// Parses [input]. Never throws.
  factory FtsQuery.parse(String input) {
    final text = input.length > maxInputLength
        ? input.substring(0, maxInputLength)
        : input;
    final tokens = <QueryToken>[];
    final seen = <String>{};
    void add(QueryToken t) {
      if (tokens.length < maxTokens && seen.add(t.expression)) tokens.add(t);
    }

    for (final piece in text.toLowerCase().split(RegExp(r'\s+'))) {
      final core = piece.replaceAll(_edgePunctuation, '');
      if (core.isEmpty) continue;
      if (_reference.hasMatch(core)) {
        add(QueryToken._(core, isReference: true));
        continue;
      }
      for (final m in _word.allMatches(core)) {
        add(QueryToken._(m.group(0)!, isReference: false));
      }
    }
    return FtsQuery._(tokens);
  }

  /// True when the query has nothing to search for.
  bool get isEmpty => tokens.isEmpty;

  /// The tokens that count: all but stop words, or all of them if the
  /// query is only stop words.
  List<QueryToken> get searchTokens {
    final meaningful = tokens.where((t) => !t.isStopWord).toList();
    return meaningful.isEmpty ? tokens : meaningful;
  }

  /// The section references in the query, e.g. `7:41`, `sr15:7:41`.
  List<String> get references => [
    for (final t in tokens)
      if (t.isReference) t.text,
  ];

  /// All [searchTokens] must match. Null if the query is empty.
  String? get allTermsExpression =>
      isEmpty ? null : searchTokens.map((t) => t.expression).join(' AND ');

  /// [allTermsExpression] with stemmed alternatives, used by the search.
  String? get stemmedAllTermsExpression => isEmpty
      ? null
      : searchTokens.map((t) => t.stemmedExpression).join(' AND ');

  /// [anyTermExpression] with stemmed alternatives.
  String? get stemmedAnyTermExpression {
    final s = searchTokens;
    return s.length < 2 ? null : s.map((t) => t.stemmedExpression).join(' OR ');
  }

  /// Any of [searchTokens] may match. Null if there are fewer than two,
  /// since it would then equal [allTermsExpression].
  String? get anyTermExpression {
    final s = searchTokens;
    return s.length < 2 ? null : s.map((t) => t.expression).join(' OR ');
  }
}

/// One token of an [FtsQuery].
class QueryToken {
  QueryToken._(this.text, {required this.isReference});

  /// Lower-cased token text, e.g. `vattenkärl` or `sr15:7:41`.
  final String text;

  /// A section reference such as `7:41`: matched as an exact phrase.
  final bool isReference;

  bool get isStopWord => !isReference && FtsQuery.stopWords.contains(text);

  /// The FTS5 expression: always a quoted phrase; a prefix phrase for
  /// words of 3+ characters that aren't plain numbers.
  String get expression {
    final prefix =
        !isReference &&
        text.runes.length >= 3 &&
        !FtsQuery._digits.hasMatch(text);
    final quoted = '"${text.replaceAll('"', '""')}"';
    return prefix ? '$quoted*' : quoted;
  }

  /// Like [expression], but a word with an inflection ending also matches
  /// its stem: `("golvbrunnen"* OR "golvbrunn"*)`.
  String get stemmedExpression {
    if (isReference || text.runes.length < 3) return expression;
    if (FtsQuery._digits.hasMatch(text)) return expression;
    final stem = trimInflection(text);
    if (stem == text) return expression;
    return '($expression OR "${stem.replaceAll('"', '""')}"*)';
  }

  static const _irregular = {
    'vattnet': 'vatten',
    'vattnen': 'vatten',
    'vattnets': 'vatten',
  };

  static const _endings = [
    'arna', 'erna', 'orna', 'heten', 'ande', 'ende', 'arne', 'ade', //
    'en', 'et', 'na', 'ar', 'er', 'or', 'at', 'as', 's', 'n', 't',
  ];

  /// Trims one common Swedish inflection ending, so `golvbrunnen` finds
  /// `golvbrunn`. Words under 5 characters are left alone, and the stem
  /// keeps at least 4 characters. Longest ending wins.
  static String trimInflection(String word) {
    final irregular = _irregular[word];
    if (irregular != null) return irregular;
    if (word.runes.length < 5) return word;
    for (final e in _endings) {
      if (word.endsWith(e) && word.runes.length - e.runes.length >= 4) {
        return word.substring(0, word.length - e.length);
      }
    }
    return word;
  }
}

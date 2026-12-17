import '../ai/analyzer.dart';

/// Asks which type the user has before the AI is called.
///
/// How a filter or a valve is mounted or replaced depends on its type, and
/// a person in a hurry says "filtret" or "ventilen". The prompt tells the
/// model to ask first, but models often answer for every type at once. For
/// these parts the app asks itself: at once, offline and every time.
abstract final class Clarify {
  /// The types are the ones in MCF0197:utrustning:alla.
  static const filter =
      'Det finns flera sorters filter: FAG-filter, gas- och dimfilter och '
      'sandfilter. Ser du vilket du har? Titta efter en märkning. Skriv vad '
      'det står, eller skicka en bild, så kan jag hjälpa dig vidare.';
  static const valve =
      'Det finns flera sorters ventiler, till exempel övertrycksventil och '
      'stötvågsventil. Ser du vilken du har? Titta efter en märkning. Skriv '
      'vad det står, eller skicka en bild, så kan jag hjälpa dig vidare.';

  static RegExp _re(String pattern) =>
      RegExp(pattern, caseSensitive: false, unicode: true);

  /// "Hur byter jag …", "Hur ska … monteras": how to do something with it.
  static final _howTo = _re(
    r'(?<!\p{L})hur\s+(?!ofta|många|mycket|länge|gammal|stor)'
    r'(?=.*(?<!\p{L})(?:byt(?:a|er|s|as|es)?|(?:de)?monter\p{L}*'
    r'|installer\p{L}*|laga\p{L}*|reparer\p{L}*|koppl\p{L}*|anslut\p{L}*'
    r'|sätt(?:a|er|s)?|fäst(?:a|er|s)?)(?!\p{L}))',
  );

  /// The bare words only: "övertrycksventilen" already says the type.
  static final _filter = _re(
    r'(?<!\p{L})(?:skydds)?filt(?:er|ret|ren)(?!\p{L})',
  );
  static final _valve = _re(r'(?<!\p{L})ventil(?:en|er|erna)?(?!\p{L})');

  static final _type = _re(
    r'(?<!\p{L})(?:FAG|gas|dim|sand|kol|aerosol|stötvåg|övertryck'
    r'|avstängning|tallrik|modell|märk|typ\s+\p{N})',
  );

  /// The question to ask back, or null when the AI should answer.
  ///
  /// Never with a photo, and only once per conversation: a user who can't
  /// tell still gets help.
  static String? questionFor(AskRequest r) {
    if (r.photos.isNotEmpty || !_howTo.hasMatch(r.question)) return null;
    for (final t in r.history) {
      if (t.role == ChatRole.user && _type.hasMatch(t.text)) return null;
      if (t.role == ChatRole.assistant &&
          (t.text.contains(filter) || t.text.contains(valve))) {
        return null;
      }
    }
    if (_type.hasMatch(r.question)) return null;
    if (_filter.hasMatch(r.question)) return filter;
    if (_valve.hasMatch(r.question)) return valve;
    return null;
  }
}
